import 'dart:ffi';
import 'package:sqlite3/open.dart';
import 'package:sqlite3/sqlite3.dart' as sqlite;
import 'dart:io';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:isar_community/isar.dart';
import 'package:path_provider_platform_interface/path_provider_platform_interface.dart';
import 'package:mocktail/mocktail.dart';
import 'package:pennypilot/src/data/database/app_database.dart' as drift;
import 'package:pennypilot/src/data/local/database_service.dart';
import 'package:pennypilot/src/data/models/transaction_model.dart';
import 'package:pennypilot/src/services/backup_service.dart';
import 'package:pennypilot/src/services/privacy_service.dart';
import 'package:pennypilot/src/presentation/providers/privacy_provider.dart';
import 'package:pennypilot/src/presentation/widgets/biometric_gate.dart';

class SandboxPaths extends PathProviderPlatform {
  final String dir;
  SandboxPaths(this.dir);
  @override
  Future<String?> getApplicationDocumentsPath() async => dir;
  @override
  Future<String?> getTemporaryPath() async => dir;
}

class MockPrivacy extends Mock implements PrivacyService {}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  if (Platform.isLinux) {
    open.overrideFor(
        OperatingSystem.linux, () => DynamicLibrary.open('libsqlite3.so.0'));
  }
  test('Raw receipt migration reads the original file without changing it',
      () async {
    final folder = await Directory.systemTemp.createTemp('pilot-legacy');
    final original = PathProviderPlatform.instance;
    PathProviderPlatform.instance = SandboxPaths(folder.path);
    try {
      final source = File('${folder.path}/pennypilot.db');
      final raw = sqlite.sqlite3.open(source.path);
      raw.execute('CREATE TABLE receipts(vendor TEXT,amount REAL,date TEXT)');
      raw.execute("INSERT INTO receipts VALUES('Market',14.99,'2025-11-30')");
      raw.dispose();
      final before = await source.readAsBytes();
      final db = drift.AppDatabase();
      try {
        final item = await db.select(db.receipts).getSingle();
        expect(item.vendor, 'Market');
        expect(item.amount, 14.99);
        expect(item.date, DateTime(2025, 11, 30));
        expect(await source.readAsBytes(), before);
      } finally {
        await db.close();
      }
    } finally {
      PathProviderPlatform.instance = original;
      await folder.delete(recursive: true);
    }
  });
  test(
      'Upgrade preserves v2 scan IDs, values and dates and normalizes new rows',
      () async {
    final folder = await Directory.systemTemp.createTemp('pilot-upgrade');
    final original = PathProviderPlatform.instance;
    PathProviderPlatform.instance = SandboxPaths(folder.path);
    try {
      final initial = drift.AppDatabase();
      await initial.customSelect('SELECT 1').get();
      await initial.close();
      final raw = sqlite.sqlite3.open('${folder.path}/pennypilot_v2.db');
      raw.execute('DROP TRIGGER normalize_transactions_created_at');
      raw.execute('PRAGMA user_version=2');
      raw.execute(
          "INSERT INTO transactions (id,merchant_name,amount,date,created_at) VALUES (42,'Coffee',3.25,1704067200,'2024-01-02 03:04:05')");
      raw.dispose();
      final db = drift.AppDatabase();
      try {
        final item = await db.select(db.transactions).getSingle();
        expect(item.id, 42);
        expect(item.amount, 3.25);
        expect(item.date.toUtc(), DateTime.utc(2024));
        expect(item.createdAt.toUtc(), DateTime.utc(2024, 1, 2, 3, 4, 5));
        await db.into(db.transactions).insert(
            drift.TransactionsCompanion.insert(
                merchantName: 'Market', amount: 3, date: DateTime.now()));
        expect(await db.select(db.transactions).get(), hasLength(2));
      } finally {
        await db.close();
      }
    } finally {
      PathProviderPlatform.instance = original;
      await folder.delete(recursive: true);
    }
  });
  test('CSV and confirmed reset cover Drift and Isar in a disposable directory',
      () async {
    final folder = await Directory.systemTemp.createTemp('pilot-local-check');
    final original = PathProviderPlatform.instance;
    PathProviderPlatform.instance = SandboxPaths(folder.path);
    await Isar.initializeIsarCore(download: true);
    final db = await DatabaseService(folder.path).db;
    final scans = drift.AppDatabase();
    try {
      final backup = BackupService(scans, db);
      await scans.into(scans.transactions).insert(
          drift.TransactionsCompanion.insert(
              merchantName: 'Scan Market', amount: 3.25, date: DateTime.now()));
      await db.writeTxn(() => db.transactionModels.put(TransactionModel()
        ..merchantName = '=Sample()'
        ..amount = 19
        ..currency = 'EUR'
        ..kind = TransactionKind.income
        ..origin = TransactionOrigin.manual
        ..date = DateTime.now()
        ..createdAt = DateTime.now()));
      final csv = await backup.transactionCsv();
      expect(csv, contains('Scan Market'));
      expect(csv, contains("'=Sample()"));
      expect(csv, contains('Income,manual'));
      await backup.nuclearWipe();
      expect(await db.transactionModels.count(), 0);
      expect(await scans.select(scans.transactions).get(), isEmpty);
    } finally {
      await db.close(deleteFromDisk: true);
      await scans.close();
      PathProviderPlatform.instance = original;
      await folder.delete(recursive: true);
    }
  });
  testWidgets('App lock covers content on launch, unlock and background return',
      (tester) async {
    final privacy = MockPrivacy();
    when(() => privacy.isBiometricEnabled).thenReturn(true);
    var approved = false;
    when(() => privacy.authenticate()).thenAnswer((_) async => approved);
    await tester.pumpWidget(ProviderScope(
        overrides: [privacyServiceProvider.overrideWithValue(privacy)],
        child: MaterialApp(
            builder: (_, child) => BiometricGate(child: child!),
            home: const Scaffold(body: Text('Ledger contents')))));
    await tester.pumpAndSettle();
    expect(find.text('Ledger contents'), findsNothing);
    approved = true;
    await tester.tap(find.text('Unlock'));
    await tester.pumpAndSettle();
    expect(find.text('Ledger contents'), findsOneWidget);
    approved = false;
    tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.paused);
    tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.resumed);
    await tester.pumpAndSettle();
    expect(find.text('Unlock'), findsOneWidget);
    expect(find.text('Ledger contents'), findsNothing);
    verify(() => privacy.authenticate()).called(3);
  });
}
