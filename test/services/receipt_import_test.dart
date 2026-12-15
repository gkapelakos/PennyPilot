import 'dart:io';
import 'package:flutter_test/flutter_test.dart';
import 'package:isar_community/isar.dart';
import 'package:mocktail/mocktail.dart';
import 'package:pennypilot/src/data/local/database_service.dart';
import 'package:pennypilot/src/data/models/category_model.dart';
import 'package:pennypilot/src/data/models/email_sender_preference_model.dart';
import 'package:pennypilot/src/data/models/receipt_line_item_model.dart';
import 'package:pennypilot/src/data/models/transaction_model.dart';
import 'package:pennypilot/src/services/categorization_service.dart';
import 'package:pennypilot/src/services/email_service.dart';
import 'package:pennypilot/src/services/mail_sources.dart';
import 'package:pennypilot/src/services/merchant_normalization_service.dart';
import 'package:pennypilot/src/services/receipt_extraction_service.dart';
import 'package:pennypilot/src/services/subscription_intelligence_service.dart';
import 'email_service_test.dart' show MockAuthService, MockPrivacyService;

void main() {
  const account = MailAccount(MailProvider.gmail, 'reader@example.com');
  late Directory dir;
  late Isar db;
  late MockAuthService auth;
  late MockPrivacyService privacy;
  late EmailService service;
  late CategorizationService categories;
  final day = DateTime(2026, 1, 1);
  final mail = ReceiptMail('one', 'Netflix <billing@netflix.com>',
      'Your receipt', 'Subscription 11.50\nTotal 12,49 €\nSave €3.00', day);
  setUpAll(() async {
    await Isar.initializeIsarCore(download: true);
  });
  setUp(() async {
    dir = await Directory.systemTemp.createTemp('pilot_mail');
    db = await DatabaseService(dir.path).db;
    auth = MockAuthService();
    privacy = MockPrivacyService();
    when(() => privacy.isLocalOnlyMode).thenReturn(false);
    when(() => auth.accounts()).thenAnswer((_) async => [account]);
    when(() => auth.messages(account)).thenAnswer((_) => Stream.value(mail));
    when(() => auth.synced(account)).thenAnswer((_) async {});
    categories = CategorizationService(db);
    await categories.initializeDefaultCategories();
    final normalizer = MerchantNormalizationService(db);
    await normalizer.initializeDefaultRules();
    service = EmailService(
        auth,
        ReceiptExtractionService(normalizer),
        SubscriptionIntelligenceService(db, categories),
        categories,
        privacy,
        db);
  });
  tearDown(() async {
    await db.close(deleteFromDisk: true);
    await dir.delete(recursive: true);
  });

  test(
      'Preview is read-only. Repeated imports save a single dated receipt with line items and sender stats',
      () async {
    final preview = (await service.previewScan()).single;
    expect(preview.amount, 12.49);
    expect(preview.currency, 'EUR');
    expect(preview.date, day);
    expect((await db.categoryModels.get(preview.categoryId!))!.name,
        'Entertainment & Subscriptions');
    expect(await db.transactionModels.count(), 0);
    expect(await db.emailSenderPreferenceModels.count(), 0);
    verifyNever(() => auth.synced(account));
    expect(await service.scanEmails(), 1);
    expect(await service.scanEmails(), 0);
    expect(await service.previewScan(), isEmpty);
    expect(await db.receiptLineItemModels.count(), greaterThan(0));
    expect(await db.transactionModels.count(), 1);
    expect(
        (await db.emailSenderPreferenceModels.where().findAll())
            .single
            .totalTransactionsExtracted,
        1);
    verify(() => auth.synced(account)).called(2);
  });
  test(
      'A blocked sender is skipped in both paths and local-only mode never fetches',
      () async {
    await db.writeTxn(() => db.emailSenderPreferenceModels.put(
        EmailSenderPreferenceModel(
            senderEmail: 'billing@netflix.com',
            senderDomain: 'netflix.com',
            createdAt: day,
            scanEnabled: false)));
    expect(await service.previewScan(), isEmpty);
    expect(await service.scanEmails(), 0);
    when(() => privacy.isLocalOnlyMode).thenReturn(true);
    expect(await service.previewScan(), isEmpty);
    expect(await service.scanEmails(account: account), 0);
    verify(() => auth.messages(account)).called(2);
  });
  test('Switching Gmail connection methods does not duplicate a receipt',
      () async {
    ReceiptMail receipt(String id) => ReceiptMail(
        id,
        mail.sender,
        'Your receipt',
        '03/04/2025\nSubtotal 109,00 €\nTOTAL TTC\n127,45 €',
        day,
        messageId: '<invoice@shop.example>');
    when(() => auth.messages(account))
        .thenAnswer((_) => Stream.value(receipt('abc')));
    expect(await service.scanEmails(), 1);
    when(() => auth.messages(account))
        .thenAnswer((_) => Stream.value(receipt('7:42')));
    expect(await service.scanEmails(), 0);
    final tx = (await db.transactionModels.where().findAll()).single;
    expect(tx.amount, 127.45);
    expect(tx.date, DateTime(2025, 4, 3));
  });
  test('Provider failures are safe to display and do not advance sync time',
      () async {
    when(() => auth.messages(account))
        .thenAnswer((_) => Stream.error(Exception('private token')));
    await expectLater(
        service.scanEmails(),
        throwsA(isA<MailFailure>().having((e) => e.message, 'safe message',
            isNot(contains('private token')))));
    verifyNever(() => auth.synced(account));
  });
  test(
      'Targeted rescan filters senders, handles European thousands, and distinguishes Uber Eats',
      () async {
    const sender = 'orders@uber.com';
    when(() => auth.messages(account, sender: sender))
        .thenAnswer((_) => Stream.fromIterable([
              mail,
              ReceiptMail('two', sender, 'Uber Eats receipt',
                  'Total: 1.234,56 EUR', day)
            ]));
    expect(await service.scanEmails(sender: sender), 1);
    final row = (await db.transactionModels.where().findAll()).single;
    expect(row.merchantName, 'Uber Eats');
    expect(row.amount, 1234.56);
    expect(
        (await db.categoryModels.get(row.categoryId!))!.name, 'Food & Dining');
    verifyNever(() => auth.synced(account));
  });
  test(
      'Merchant matches are whole words, specific and learn explicit category choices',
      () async {
    expect(await categories.categorizeMerchant('Hubert'), isNull);
    final rides = await categories.categorizeMerchant('UBER * TRIP');
    expect((await db.categoryModels.get(rides!))!.name, 'Transportation');
    final food = await categories.categorizeMerchant('Uber-Eats');
    expect(food, isNot(rides));
    await categories.updateUserMapping('Uber', food!);
    expect(await categories.categorizeMerchant('UBER'), food);
  });
}
