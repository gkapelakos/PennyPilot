import '../local/vault.dart';
import 'dart:io';
import 'package:flutter/foundation.dart';
import 'package:drift/drift.dart';
import 'package:drift/native.dart';
import 'package:sqlite3/sqlite3.dart' as sqlite;
import 'package:path_provider/path_provider.dart';
import 'package:path/path.dart' as p;

import 'daos/receipt_dao.dart';
import 'daos/transaction_dao.dart';

part 'app_database.g.dart';

@DriftDatabase(
  include: {'tables.drift'},
  daos: [ReceiptDao, TransactionDao],
)
class AppDatabase extends _$AppDatabase {
  AppDatabase() : super(_openConnection());

  @override
  int get schemaVersion => 3;

  @override
  MigrationStrategy get migration => MigrationStrategy(
        onCreate: (m) async {
          await m.createAll();
          await _normalizeCreationTimes();
        },
        onUpgrade: (m, from, to) async {
          await transaction(() async {
            if (from == 1) await m.createTable(receipts);
            if (from < 3) await _normalizeCreationTimes();
          });
        },
        beforeOpen: (details) async {
          if (details.wasCreated) await _importLegacyReceipts();
        },
      );

  // SQLite CURRENT_TIMESTAMP defaults produce UTC text. Drift expects
  // integer Unix seconds. Preserve rows and IDs, including on v2 upgrades.
  Future<void> _normalizeCreationTimes() async {
    for (final table in allTables) {
      final name = table.actualTableName;
      if (!table.$columns.any((column) => column.$name == 'created_at')) {
        continue;
      }
      await customStatement('''
        UPDATE "$name" SET created_at=CAST(strftime('%s', created_at) AS INTEGER)
        WHERE typeof(created_at)='text' AND strftime('%s', created_at) IS NOT NULL
      ''');
      // Keep old table defaults working without rebuilding linked tables.
      await customStatement('''
        CREATE TRIGGER IF NOT EXISTS "normalize_${name}_created_at"
        AFTER INSERT ON "$name" WHEN typeof(NEW.created_at)='text'
        BEGIN
          UPDATE "$name" SET created_at=CAST(strftime('%s', NEW.created_at) AS INTEGER)
          WHERE id=NEW.id;
        END
      ''');
    }
  }

  // Raw v1 files have a different schema. Opening one as an AppDatabase
  // would incorrectly run the current migrations against the source file.
  Future<void> _importLegacyReceipts() async {
    final folder = await getApplicationDocumentsDirectory();
    final source = File(p.join(folder.path, 'pennypilot.db'));
    if (!await source.exists()) return;
    try {
      final legacy =
          sqlite.sqlite3.open(source.path, mode: sqlite.OpenMode.readOnly);
      try {
        if (Platform.isAndroid) {
          Vault.unlock(legacy, await Vault.key(folder.path));
        }
        final rows = legacy.select('SELECT vendor, amount, date FROM receipts');
        await transaction(() async {
          for (final row in rows) {
            final raw = row['date'];
            final date = raw is int
                ? DateTime.fromMillisecondsSinceEpoch(
                    raw.abs() < 100000000000 ? raw * 1000 : raw)
                : DateTime.parse(raw as String);
            await receiptDao.insertReceipt(ReceiptsCompanion.insert(
                vendor: row['vendor'] as String,
                amount: (row['amount'] as num).toDouble(),
                date: date));
          }
        });
      } finally {
        legacy.dispose();
      }
    } catch (error) {
      debugPrint(
          'Legacy receipts could not be imported (${error.runtimeType}). Source retained.');
    }
  }

  // --- Existing Queries (Wrapped in DAOs or directly here for backward compatibility) ---

  Stream<List<Subscription>> watchAllSubscriptions() {
    return select(subscriptions).watch();
  }

  Stream<double> watchMonthlySubscriptionTotal() {
    return select(subscriptions).watch().map((subs) {
      double total = 0;
      for (final sub in subs) {
        switch (sub.frequency) {
          case 0:
            total += sub.amount * 4;
            break;
          case 1:
            total += sub.amount * 2;
            break;
          case 2:
            total += sub.amount;
            break;
          case 3:
            total += sub.amount / 3;
            break;
          case 4:
            total += sub.amount / 6;
            break;
          case 5:
            total += sub.amount / 12;
            break;
          default:
            total += sub.amount;
        }
      }
      return total;
    });
  }

  Future<void> upsertSubscription(SubscriptionsCompanion entry) async {
    await into(subscriptions).insertOnConflictUpdate(entry);
  }
}

LazyDatabase _openConnection() {
  return LazyDatabase(() async {
    final dbFolder = await getApplicationDocumentsDirectory();
    final v2File = File(p.join(dbFolder.path, 'pennypilot_v2.db'));
    final v1File = File(p.join(dbFolder.path, 'pennypilot.sqlite'));

    if (Platform.isAndroid) {
      final key = await Vault.key(dbFolder.path);
      for (final file in [
        v2File,
        v1File,
        File(p.join(dbFolder.path, 'pennypilot.db'))
      ]) {
        Vault.migrate(file, key);
      }
      if (!await v2File.exists() && await v1File.exists()) {
        await v1File.copy(v2File.path);
      }
      return NativeDatabase(v2File, setup: (db) => Vault.unlock(db, key));
    }
    // Move from v1 drift file to v2 if necessary, or just use the same file renaming logic
    if (!await v2File.exists() && await v1File.exists()) {
      await v1File.copy(v2File.path);
      // We keep the old one as fallback until we are sure?
      // User said "BACKWARDS COMPATIBLE - New APK reads v1 DB without wipe"
    }

    return NativeDatabase(v2File);
  });
}
