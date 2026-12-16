import 'dart:io';
import 'package:pennypilot/src/services/nearby_ledger.dart';
import 'dart:convert';
import 'dart:typed_data';
import 'package:cryptography/cryptography.dart';
import 'package:enough_mail/enough_mail.dart' as imap;
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:pennypilot/src/data/models/transaction_model.dart';
import 'package:pennypilot/src/data/models/subscription_model.dart';
import 'package:pennypilot/src/presentation/providers/ledger_provider.dart';
import 'package:pennypilot/src/presentation/widgets/home_publisher.dart';
import 'package:pennypilot/src/presentation/widgets/renewal_settings.dart';
import 'package:pennypilot/src/services/auth_service.dart';
import 'package:pennypilot/src/services/ledger_exchange.dart';
import 'package:pennypilot/src/services/mail_sources.dart';

void main() {
  final now = DateTime(2026, 1, 2);
  Entry purchase(int day, {String currency = 'EUR', bool income = false}) =>
      Entry.local(
          TransactionModel()
            ..date = DateTime(2026, 1, day)
            ..createdAt = now
            ..currency = currency
            ..merchantName = 'Αθήνα'
            ..amount = 12.50
            ..kind = income ? TransactionKind.income : TransactionKind.expense,
          null);
  test('Two-way session exchanges authenticated purchases', () async {
    final host = NearbyLedger(), guest = NearbyLedger();
    final ip = InternetAddress.loopbackIPv4;
    final port = await host.listen(ip);
    final code = NearbyLedger.newCode();
    final results = await Future.wait([
      host.exchange(code, [LedgerExchange.row(purchase(1))]),
      guest.exchange(code, [LedgerExchange.row(purchase(2))],
          address: ip, port: port)
    ]);
    expect(results.first.single.date.day, 2);
    expect(results.last.single.date.day, 1);
  });
  test('Mismatched pairing codes fail before ledger transfer', () async {
    final host = NearbyLedger(), guest = NearbyLedger();
    final ip = InternetAddress.loopbackIPv4;
    final port = await host.listen(ip);
    await Future.wait([
      expectLater(host.exchange(NearbyLedger.newCode(), []), throwsA(anything)),
      expectLater(
          guest.exchange(NearbyLedger.newCode(), [], address: ip, port: port),
          throwsA(anything)),
    ]);
  });
  test('Home totals isolate month, currency and direction', () {
    expect(
        ledgerTotals([
          purchase(0),
          purchase(1),
          purchase(2),
          purchase(2, currency: 'USD'),
          purchase(2, income: true)
        ], now, 'EUR'),
        (today: 12.5, expenses: 25.0, income: 12.5));
  });
  test('Renewals group same-day trials and skip cancelled bills', () {
    SubscriptionModel bill(int day, SubscriptionLifecycleState state) =>
        SubscriptionModel(
            serviceName: 'Music',
            amount: 3,
            firstSeenDate: now,
            createdAt: now,
            nextRenewalDate: DateTime(2026, 2, day),
            lifecycleState: state);
    expect(
        reminderDates([
          bill(1, SubscriptionLifecycleState.trial),
          bill(1, SubscriptionLifecycleState.active),
          bill(2, SubscriptionLifecycleState.cancelled)
        ], now),
        [DateTime(2026, 1, 31, 9).millisecondsSinceEpoch.toString()]);
  });
  test('Encrypted exchange preserves repeated purchases and rejects tampering',
      () async {
    const password = 'sample strong test password';
    final rows = [purchase(2), purchase(2)];
    final bytes = await LedgerExchange.seal(
        password, rows.map(LedgerExchange.row).toList());
    expect(utf8.decode(bytes, allowMalformed: true), isNot(contains('Αθήνα')));
    final read = await LedgerExchange.open(password, bytes);
    expect(LedgerExchange.additions(rows, read), isEmpty);
    expect(LedgerExchange.additions(rows.take(1), read), hasLength(1));
    bytes.last ^= 1;
    await expectLater(LedgerExchange.open(password, bytes),
        throwsA(isA<SecretBoxAuthenticationError>()));
  }, timeout: const Timeout(Duration(minutes: 2)));
  test('MIME attachment validated before sending to PDF renderer', () {
    final pdf = utf8.encode('%PDF-1.6 test');
    final message = imap.MimeMessage.parseFromData(utf8.encode([
      'From: store@example.org',
      'Subject: receipt',
      'MIME-Version: 1.0',
      'Content-Type: multipart/mixed; boundary="m"',
      '',
      '--m',
      'Content-Type: application/pdf',
      'Content-Transfer-Encoding: base64',
      '',
      base64Encode(pdf),
      '--m--',
      ''
    ].join('\r\n')));
    expect(ReceiptMail.mime('x', message).pdf, pdf);
    expect(validPdf(Uint8List(3000001)), isNull);
    expect(validPdf(utf8.encode('not a PDF')), isNull);
  });
  test('Graph fetches bounded PDF on same origin', () async {
    expect(AuthService.validClient('abcd'), false);
    expect(
        AuthService.validClient('12345678-1234-1234-1234-123456789abc'), true);
    final pdf = utf8.encode('%PDF-1.6 test');
    final api = MailApi(MailProvider.outlook, (_) async => 'test',
        client: MockClient((request) async {
      expect(request.url.host, 'graph.microsoft.com');
      if (request.url.path.endsWith('/attachments')) {
        return http.Response(
            '{"value":[{"id":"a","size":20,"contentType":"application/pdf"}]}',
            200);
      }
      if (request.url.path.endsWith('/a')) {
        return http.Response(
            jsonEncode({'contentBytes': base64Encode(pdf)}), 200);
      }
      return http.Response(
          '{"value":[{"id":"m","hasAttachments":true,"receivedDateTime":"2026-01-02T00:00:00Z"}]}',
          200);
    }));
    addTearDown(api.close);
    expect((await api.outlook().single).pdf, pdf);
  });
}
