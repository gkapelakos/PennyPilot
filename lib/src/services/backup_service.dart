import 'package:isar_community/isar.dart';
import '../data/models/transaction_model.dart';
import 'dart:io';
import 'package:pennypilot/src/data/database/app_database.dart';
import 'package:logging/logging.dart';
import 'package:path_provider/path_provider.dart';
import 'package:csv/csv.dart';
import 'package:share_plus/share_plus.dart';

class BackupService {
  final AppDatabase _db;
  final _logger = Logger('BackupService');

  final Isar _isar;
  BackupService(this._db, this._isar);

  Future<String> transactionCsv() async {
    final transactions = await _db.select(_db.transactions).get();

    final List<List<dynamic>> rows = [
      [
        'Date',
        'Merchant',
        'Amount',
        'Currency',
        'Category ID',
        'Is Subscription',
        'Type',
        'Source',
      ]
    ];

    for (final t in transactions) {
      rows.add([
        t.date.toIso8601String(),
        _csvText(t.merchantName),
        t.amount,
        t.currency,
        t.categoryId ?? '',
        t.isSubscription ? 'Yes' : 'No',
        t.kind == 0 ? 'Income' : 'Expense',
        'Scan',
      ]);
    }

    for (final t
        in await _isar.transactionModels.where().sortByDateDesc().findAll()) {
      rows.add([
        t.date.toIso8601String(),
        _csvText(t.merchantName),
        t.amount,
        t.currency,
        t.categoryId ?? '',
        t.isSubscription ? 'Yes' : 'No',
        t.kind == TransactionKind.income ? 'Income' : 'Expense',
        t.origin.name
      ]);
    }
    return const ListToCsvConverter().convert(rows);
  }

  String _csvText(String value) =>
      RegExp(r'^\s*[=+@-]').hasMatch(value) ? "'$value" : value;

  Future<void> exportToCsv() async {
    try {
      final csvData = await transactionCsv();
      final tempDir = await getTemporaryDirectory();
      final csvFile = File('${tempDir.path}/pennypilot_transactions.csv');
      await csvFile.writeAsString(csvData);

      await Share.shareXFiles([XFile(csvFile.path)],
          text: 'PennyPilot Transactions CSV');
    } catch (e) {
      _logger.severe('CSV Export failed', e);
      rethrow;
    }
  }

  /// The "Nuclear Option": Delete all data
  Future<void> nuclearWipe() async {
    try {
      _logger.warning('EXECUTING NUCLEAR WIPE');

      await _db.transaction(() async {
        await _db.delete(_db.splits).go();
        await _db.delete(_db.receipts).go();
        await _db.delete(_db.transactions).go();
        await _db.delete(_db.subscriptions).go();
        await _db.delete(_db.mappings).go();
        await _db.delete(_db.budgets).go();
        await _db.delete(_db.categories).go();
      });
      await _isar.writeTxn(() => _isar.clear());
      final exported = File(
          '${(await getTemporaryDirectory()).path}/pennypilot_transactions.csv');
      if (await exported.exists()) await exported.delete();

      _logger.info('Nuclear wipe complete');
    } catch (e) {
      _logger.severe('Nuclear wipe failed', e);
      rethrow;
    }
  }
}
