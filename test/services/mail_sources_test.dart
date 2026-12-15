import 'dart:convert';
import 'package:enough_mail/enough_mail.dart' as imap;
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:mocktail/mocktail.dart';
import 'package:pennypilot/src/services/mail_sources.dart';

class FakeImap extends Mock implements imap.ImapClient {}

class SearchResponse extends Mock implements imap.SearchImapResult {}

class FetchResponse extends Mock implements imap.FetchImapResult {}

const raw =
    'From: Netflix <billing@netflix.com>\r\nSubject: Receipt\r\nContent-Type: text/html; charset=utf-8\r\n\r\n<table><tr><td>Total</td><td>12,49&nbsp;&euro;</td></tr></table><script>99.99</script>';

void main() {
  test(
      'Gmail retries unauthorized calls with a fresh token, pages, and decodes MIME',
      () async {
    var token = 'expired';
    final api = MailApi(MailProvider.gmail,
        (refresh) async => refresh ? token = 'renewed' : token,
        client: MockClient((request) async {
      expect(request.url.host, 'gmail.googleapis.com');
      if (request.headers['Authorization'] == 'Bearer expired') {
        return http.Response('', 401);
      }
      expect(request.headers['Authorization'], 'Bearer renewed');
      if (request.url.path.endsWith('/profile')) {
        return http.Response('{"emailAddress":"reader@example.com"}', 200);
      }
      if (request.url.path.endsWith('/messages')) {
        expect(request.url.queryParameters['q'],
            contains('from:billing@netflix.com'));
        return http.Response(
            request.url.queryParameters['pageToken'] == 'second'
                ? '{"messages":[{"id":"b"}]}'
                : '{"messages":[{"id":"a"}],"nextPageToken":"second"}',
            200);
      }
      expect(request.url.queryParameters['format'], 'raw');
      return http.Response(
          jsonEncode(
              {'raw': base64Url.encode(utf8.encode(raw)).replaceAll('=', '')}),
          200);
    }));
    addTearDown(api.close);
    expect(await api.profile(), 'reader@example.com');
    final items = await api.gmail(sender: 'billing@netflix.com').toList();
    expect(items.map((e) => e.id), ['a', 'b']);
    expect(items.first.body, contains('12,49 €'));
    expect(items.first.body, isNot(contains('99.99')));
    expect(items.first.sender, contains('billing@netflix.com'));
  });
  test('Graph reads plain receipts and refuses cross-origin pagination',
      () async {
    var calls = 0;
    final api = MailApi(MailProvider.outlook, (_) async => 'token',
        client: MockClient((request) async {
      calls++;
      expect(request.headers['Authorization'], 'Bearer token');
      expect(request.headers['Prefer'], contains('ImmutableId'));
      expect(request.url.host, 'graph.microsoft.com');
      return http.Response(
          jsonEncode({
            'value': [
              {
                'id': 'one',
                'subject': 'Invoice',
                'receivedDateTime': '2026-03-04T00:00:00Z',
                'body': {'contentType': 'text', 'content': 'Total EUR 10.00'},
                'from': {
                  'emailAddress': {
                    'name': 'Uber',
                    'address': 'receipts@uber.com'
                  }
                }
              }
            ],
            '@odata.nextLink': 'https://example.com/not-graph'
          }),
          200);
    }));
    addTearDown(api.close);
    await expectLater(
        api.outlook(),
        emitsInOrder([
          isA<ReceiptMail>()
              .having((m) => m.sender, 'sender', 'Uber <receipts@uber.com>')
              .having((m) => m.body, 'text', 'Total EUR 10.00'),
          emitsError(isA<MailFailure>())
        ]));
    expect(calls, 1);
  });
  test('iCloud rejects ordinary passwords before making a connection',
      () async {
    final imap = FakeImap();
    await expectLater(
        ImapMailbox(MailProvider.icloud, client: imap)
            .open('test@icloud.com', 'password'),
        throwsA(isA<MailFailure>()));
    verifyZeroInteractions(imap);
  });
  test('iCloud uses UID validity and fetches without setting the seen flag',
      () async {
    final client = FakeImap();
    final search = SearchResponse();
    final fetch = FetchResponse();
    when(() => client.uidSearchMessages(
            searchCriteria: any(named: 'searchCriteria')))
        .thenAnswer((_) async => search);
    when(() => search.matchingSequence)
        .thenReturn(imap.MessageSequence.fromId(42));
    when(() => client.uidFetchMessage(42, 'BODY.PEEK[]'))
        .thenAnswer((_) async => fetch);
    when(() => fetch.messages)
        .thenReturn([imap.MimeMessage.parseFromText(raw)]);
    final box = imap.Mailbox(
        encodedName: 'INBOX',
        encodedPath: 'INBOX',
        flags: [imap.MailboxFlag.inbox],
        pathSeparator: '/',
        uidValidity: 7);
    final entry = await ImapMailbox(MailProvider.icloud, client: client)
        .messages(box)
        .single;
    expect(entry.id, '7:42');
    expect(entry.subject, 'Receipt');
    expect(entry.body, contains('12,49 €'));
  });
}
