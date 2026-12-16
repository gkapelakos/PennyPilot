import 'package:pennypilot/src/services/categorization_service.dart';
import 'package:pennypilot/src/services/merchant_normalization_service.dart';
import 'package:pennypilot/src/data/models/category_model.dart';
import 'package:pennypilot/src/data/models/subscription_model.dart';
import 'dart:ffi';
import 'dart:io';
import 'package:flutter_test/flutter_test.dart';
import 'package:isar_community/isar.dart';
import 'package:sqlite3/open.dart';
import 'package:sqlite3/sqlite3.dart' as sql;
import 'package:pennypilot/src/data/local/database_service.dart';
import 'package:pennypilot/src/data/local/vault.dart';
import 'package:pennypilot/src/data/models/transaction_model.dart';
import 'package:pennypilot/src/services/budget_service.dart';

void main() {
  final library = Platform.environment['SQLCIPHER_LIBRARY'];
  final key = 'a' * 64;
  group('Encrypted Android storage', () {
    setUpAll(() async {
      open.overrideForAll(() => DynamicLibrary.open(library!));
      await Isar.initializeIsarCore(download: true);
    });
    late Directory dir;
    setUp(() async {
      dir = await Directory.systemTemp.createTemp('vault');
    });
    tearDown(() async {
      await dir.delete(recursive: true);
    });
    test('Preserve SQLite data, reject wrong keys and reopen', () {
      final file = File('${dir.path}/old.db');
      final old = sql.sqlite3.open(file.path);
      old.execute(
          "CREATE TABLE receipts(id INTEGER PRIMARY KEY, name TEXT); INSERT INTO receipts VALUES (5,'PrivateShop')");
      old.userVersion = 3;
      old.dispose();
      Vault.migrate(file, key);
      Vault.migrate(file, key);
      expect(String.fromCharCodes(file.readAsBytesSync()),
          isNot(contains('PrivateShop')));
      expect(() => Vault.connect(file.path, 'b' * 64),
          throwsA(isA<sql.SqliteException>()));
      final copy = Vault.connect(file.path, key);
      expect(copy.userVersion, 3);
      expect(copy.select('SELECT name FROM receipts WHERE id=5').first['name'],
          'PrivateShop');
      copy.dispose();
    });
    test('Upgrade Isar, observe a write, roll back and restart', () async {
      final old = await DatabaseService.legacy(dir.path);
      final item = TransactionModel()
        ..amount = 19.75
        ..merchantName = 'PrivateShop'
        ..date = DateTime.now()
        ..createdAt = DateTime.now();
      await CategorizationService(old).initializeDefaultCategories();
      await MerchantNormalizationService(old).initializeDefaultRules();
      final categories = await old.categoryModels.count();
      expect(categories, greaterThan(0));
      final now = DateTime.now();
      await old.writeTxn(() => old.subscriptionModels.put(SubscriptionModel(
          serviceName: 'Radio',
          firstSeenDate: now,
          createdAt: now,
          amount: 10,
          nextRenewalDate: DateTime(now.year, now.month + 1, 1),
          anomalies: ['duplicate', 'late'])));
      final id = await old.writeTxn(() => old.transactionModels.put(item));
      await old.close();
      final db = await DatabaseService.openEncrypted(dir.path, key);
      expect((await db.transactionModels.get(id))!.merchantName, 'PrivateShop');
      await CategorizationService(db).initializeDefaultCategories();
      await MerchantNormalizationService(db).initializeDefaultRules();
      expect(await db.categoryModels.count(), categories);
      expect((await db.subscriptionModels.where().findFirst())!.anomalies,
          ['duplicate', 'late']);
      final budget = BudgetService(db);
      await budget.setBudget(limitAmount: 200);
      expect((await budget.getBudget(null))!.limitAmount, 200);
      expect(
          (await budget.calculateSafeToSpend(currency: 'USD')).remainingMonthly,
          closeTo(180.25, 0.01));
      final event = db.transactionModels.where().sortByDateDesc().watch().first;
      item.amount = 7;
      await db.writeTxn(() => db.transactionModels.put(item));
      expect((await event).single.amount, 7);
      await expectLater(db.writeTxn(() async {
        await db.transactionModels.clear();
        throw StateError('rollback');
      }), throwsStateError);
      await db.close();
      expect(File('${dir.path}/default.isar').existsSync(), false);
      final reopened = await DatabaseService.openEncrypted(dir.path, key);
      expect((await reopened.transactionModels.get(id))!.amount, 7);
      await reopened.close();
    });
  },
      skip: library == null
          ? 'Set SQLCIPHER_LIBRARY to a SQLCipher 4 shared library'
          : false);
}
