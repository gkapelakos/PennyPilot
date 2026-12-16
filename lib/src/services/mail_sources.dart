import 'dart:typed_data';
import 'package:crypto/crypto.dart';
import 'package:html/dom.dart' as dom;
import 'dart:convert';
import 'package:enough_mail/enough_mail.dart' as imap;
import 'package:html/parser.dart' as html;
import 'package:http/http.dart' as http;

enum MailProvider {
  gmail('Gmail'),
  outlook('Outlook'),
  icloud('iCloud');

  const MailProvider(this.label);
  final String label;
}

class MailAccount {
  final MailProvider provider;
  final String address;
  final DateTime? lastSync;
  const MailAccount(this.provider, this.address, [this.lastSync]);
  String get key =>
      '${provider.name}:${sha256.convert(utf8.encode(address.toLowerCase()))}';
}

class MailFailure implements Exception {
  final String message;
  const MailFailure(this.message);
  @override
  String toString() => message;
}

String mailError(Object e) => e is MailFailure
    ? e.message
    : 'Could not access mail. Check your connection and reconnect the account.';

class GmailConsentRequired extends MailFailure {
  const GmailConsentRequired()
      : super('Reconnect Gmail and grant read access.');
}

Uint8List? validPdf(Uint8List? bytes) {
  if (bytes == null || bytes.length < 5 || bytes.length > 3000000) return null;
  return String.fromCharCodes(bytes.take(5)) == '%PDF-' ? bytes : null;
}

class ReceiptMail {
  final Uint8List? pdf;
  final String id, sender, subject, body;
  final DateTime date;
  final String? messageId;
  const ReceiptMail(this.id, this.sender, this.subject, this.body, this.date,
      {this.messageId, this.pdf});
  // Gmail API IDs and IMAP UIDs differ. The MIME identifier survives a switch.
  String get stableId => messageId == null || messageId!.trim().isEmpty
      ? id
      : 'mime-${sha256.convert(utf8.encode(messageId!.trim()))}';

  factory ReceiptMail.mime(String id, imap.MimeMessage message) {
    final plain = message.decodeTextPlainPart();
    final rich = message.decodeTextHtmlPart();
    final body = plain?.trim() ?? '';
    final htmlBody = rich == null ? '' : _htmlText(rich);
    final hasPrice = RegExp(r'\d[.,]\d{2}');
    return ReceiptMail(
        id,
        message.decodeHeaderValue('from') ?? '',
        message.decodeSubject() ?? '',
        body.isEmpty ||
                (!hasPrice.hasMatch(body) && hasPrice.hasMatch(htmlBody))
            ? htmlBody
            : body,
        message.decodeDate()?.toLocal() ?? DateTime.now(),
        pdf: message.allPartsFlat
            .where((part) =>
                part.mediaType.sub == imap.MediaSubtype.applicationPdf)
            .map((part) {
              try {
                return validPdf(part.decodeContentBinary());
              } on FormatException {
                return null;
              }
            })
            .whereType<Uint8List>()
            .firstOrNull,
        messageId: message.getHeaderValue('message-id'));
  }

  static String _htmlText(String value) {
    final doc = html.parse(value);
    for (final element in doc.querySelectorAll('script,style,template')) {
      element.remove();
    }
    for (final element in doc.querySelectorAll('br,div,p,tr,td,th,li')) {
      element.nodes
          .add(dom.Text(['td', 'th'].contains(element.localName) ? ' ' : '\n'));
    }
    return doc.body?.text.replaceAll('\u00a0', ' ').trim() ?? '';
  }
}

const _subjects = [
  'receipt',
  'invoice',
  'order confirmation',
  'payment',
  'subscription',
  'bill',
  'Rechnung',
  'facture',
  'απόδειξη',
  'τιμολόγιο',
  'recibo',
  'quittung',
  'ricevuta',
  'faktura',
  'your trip',
  'your ride',
  'purchase'
];
const _timeout = Duration(seconds: 30);
const _limit = 100;

/// Access tokens are bound to one API origin, even across pagination.
class MailApi {
  MailApi(this.provider, this.token, {http.Client? client})
      : _http = client ?? http.Client();
  final MailProvider provider;
  final http.Client _http;
  final Future<String> Function(bool refresh) token;
  String get _host => switch (provider) {
        MailProvider.gmail => 'gmail.googleapis.com',
        MailProvider.outlook => 'graph.microsoft.com',
        MailProvider.icloud => throw StateError('iCloud uses IMAP'),
      };
  void close() => _http.close();

  Future<Map<String, dynamic>> _get(Uri uri, {bool retry = true}) async {
    if (uri.origin != 'https://$_host' || uri.userInfo.isNotEmpty) {
      throw const MailFailure('Invalid mailbox response.');
    }
    final request = http.Request('GET', uri)..followRedirects = false;
    request.headers['Authorization'] = 'Bearer ${await token(!retry)}';
    if (provider == MailProvider.outlook) {
      request.headers['Prefer'] =
          'outlook.body-content-type="text", IdType="ImmutableId"';
    }
    final response = await _http
        .send(request)
        .then(http.Response.fromStream)
        .timeout(_timeout);
    if (response.statusCode == 401 && retry) return _get(uri, retry: false);
    if (response.statusCode == 403 && provider == MailProvider.gmail) {
      final body = utf8.decode(response.bodyBytes, allowMalformed: true);
      if (body.contains('ACCESS_TOKEN_SCOPE_INSUFFICIENT') ||
          body.contains('insufficientPermissions')) {
        throw const GmailConsentRequired();
      }
      if (body.contains('accessNotConfigured') ||
          body.contains('SERVICE_DISABLED')) {
        throw const MailFailure(
            'The Gmail API is disabled for this build. Try a Google app password if your account supports it.');
      }
    }
    if (response.statusCode == 429) {
      throw MailFailure(
          '${provider.label} is limiting requests. Try again in a few minutes.');
    }
    if ([401, 403].contains(response.statusCode)) {
      throw MailFailure(
          '${provider.label} denied mail access. Reconnect and allow read access.');
    }
    if (response.statusCode != 200) {
      throw MailFailure(
          '${provider.label} could not load messages. Try again later.');
    }
    return jsonDecode(utf8.decode(response.bodyBytes)) as Map<String, dynamic>;
  }

  Future<String> profile() async {
    final gmail = provider == MailProvider.gmail;
    final result = await _get(gmail
        ? Uri.https(_host, '/gmail/v1/users/me/profile')
        : Uri.https(_host, '/v1.0/me', {r'$select': 'mail,userPrincipalName'}));
    final email = gmail
        ? result['emailAddress']
        : result['mail'] ?? result['userPrincipalName'];
    if (email is! String || !email.contains('@')) {
      throw const MailFailure('This account has no email address.');
    }
    if (!gmail) {
      await _get(Uri.https(
          _host, '/v1.0/me/messages', {r'$top': '1', r'$select': 'id'}));
    }
    return email;
  }

  Future<void> checkGmail() async {
    // Do not store an account until a read request succeeds. No message bodies.
    final list = await _get(Uri.https(_host, '/gmail/v1/users/me/messages',
        {'maxResults': '1', 'fields': 'messages/id'}));
    if (list.containsKey('messages') && list['messages'] is! List) {
      throw const MailFailure('Gmail returned an invalid response.');
    }
  }

  Stream<ReceiptMail> gmail({String? sender}) async* {
    String? page;
    var remaining = _limit;
    do {
      final result =
          await _get(Uri.https(_host, '/gmail/v1/users/me/messages', {
        'q':
            'subject:(${_subjects.map((s) => '"$s"').join(' OR ')}) smaller:3M -in:trash -in:spam -in:sent -in:drafts${sender == null ? '' : ' from:$sender'}',
        'maxResults': '$remaining',
        if (page != null) 'pageToken': page
      }));
      final entries = result['messages'] as List? ?? [];
      if (entries.isEmpty) return;
      for (final entry in entries) {
        final id = entry['id'] as String;
        final message = await _get(Uri.https(
            _host, '/gmail/v1/users/me/messages/$id', {'format': 'raw'}));
        final raw = base64Url.decode(message['raw'] as String);
        yield ReceiptMail.mime(id, imap.MimeMessage.parseFromData(raw));
        if (--remaining == 0) return;
      }
      page = result['nextPageToken'] as String?;
    } while (page != null);
  }

  Future<Uint8List?> _attachment(String id) async {
    final path = '/v1.0/me/messages/${Uri.encodeComponent(id)}/attachments';
    final list = await _get(Uri.https(
        _host, path, {r'$select': 'id,contentType,size', r'$top': '10'}));
    for (final a in list['value'] as List) {
      if (a['contentType'] != 'application/pdf' ||
          (a['size'] as int) > 3000000) {
        continue;
      }
      final file = await _get(
          Uri.https(_host, '$path/${Uri.encodeComponent(a['id'] as String)}'));
      final raw = file['contentBytes'];
      if (raw is String && raw.length <= 4000000) {
        return validPdf(base64Decode(raw));
      }
    }
    return null;
  }

  Stream<ReceiptMail> outlook({String? sender}) async* {
    final terms = _subjects.map((s) => 'subject:$s').join(' OR ');
    Uri? page = Uri.https(_host, '/v1.0/me/messages', {
      r'$search': '"${sender == null ? '' : 'from:$sender AND '}($terms)"',
      r'$select': 'id,subject,from,receivedDateTime,body,hasAttachments',
      r'$top': '20',
    });
    var remaining = _limit;
    while (page != null) {
      final result = await _get(page);
      final entries = result['value'] as List;
      if (entries.isEmpty) return;
      for (final entry in entries) {
        final address = entry['from']?['emailAddress'];
        final content = entry['body']?['content'] as String? ?? '';
        Uint8List? pdf;
        if (entry['hasAttachments'] == true) {
          try {
            pdf = await _attachment(entry['id']);
          } on MailFailure {
            /* Preserve readable message bodies. */
          } on FormatException {/* Invalid attachment. */}
        }
        yield ReceiptMail(
            entry['id'],
            '${address?['name'] ?? ''} <${address?['address'] ?? ''}>',
            entry['subject'] ?? '',
            entry['body']?['contentType'] == 'html'
                ? ReceiptMail._htmlText(content)
                : content,
            DateTime.parse(entry['receivedDateTime']).toLocal(),
            pdf: pdf);
        if (--remaining == 0) return;
      }
      final next = result['@odata.nextLink'] as String?;
      page = next == null ? null : Uri.parse(next);
    }
  }
}

class ImapMailbox {
  final imap.ImapClient client;
  final MailProvider provider;
  ImapMailbox(this.provider, {imap.ImapClient? client})
      : client = client ?? imap.ImapClient(defaultResponseTimeout: _timeout);
  Future<imap.Mailbox> open(String email, String password) async {
    final google = provider == MailProvider.gmail;
    if (google) {
      if (!RegExp(r'^[a-z0-9._+-]+@(gmail|googlemail)\.com$',
                  caseSensitive: false)
              .hasMatch(email) ||
          !RegExp(r'^[a-z]{16}$').hasMatch(password)) {
        throw const MailFailure(
            'Enter your Gmail address and the 16 letters from Google App Passwords.');
      }
    } else if (provider != MailProvider.icloud ||
        !RegExp(r'^[a-z0-9._+-]+@(icloud|me|mac)\.com$', caseSensitive: false)
            .hasMatch(email) ||
        !RegExp(r'^[a-zA-Z]{4}(-[a-zA-Z]{4}){3}$').hasMatch(password)) {
      throw const MailFailure(
          'Use an iCloud Mail address and a 16-letter app-specific password with hyphens.');
    }
    await client
        .connectToServer(google ? 'imap.gmail.com' : 'imap.mail.me.com', 993,
            isSecure: true)
        .timeout(_timeout);
    try {
      await client.login(email, password);
    } on imap.ImapException {
      throw MailFailure(
          '${provider.label} sign-in failed. Check your address and app-specific password.');
    }
    return client.examineMailbox(imap.Mailbox(
        encodedName: 'INBOX',
        encodedPath: 'INBOX',
        flags: [imap.MailboxFlag.inbox],
        pathSeparator: '/'));
  }

  Stream<ReceiptMail> messages(imap.Mailbox inbox, {String? sender}) async* {
    final query = _subjects
        .where((s) => s.codeUnits.every((c) => c < 128))
        .map((s) => 'SUBJECT "$s"')
        .reduce((a, b) => 'OR $a $b');
    final search = await client.uidSearchMessages(
        searchCriteria:
            'UNDELETED SMALLER 3000000 ${sender == null ? '' : 'FROM "$sender" '}$query');
    final ids = search.matchingSequence?.toList() ?? <int>[];
    for (final uid in ids.reversed.take(_limit)) {
      final result = await client.uidFetchMessage(uid, 'BODY.PEEK[]');
      for (final item in result.messages) {
        yield ReceiptMail.mime('${inbox.uidValidity}:$uid', item);
      }
    }
  }

  Future<void> close() async {
    if (client.isConnected) await client.disconnect();
  }
}
