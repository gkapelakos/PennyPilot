import 'dart:convert';
import 'dart:io';
import 'package:enough_mail/enough_mail.dart' as imap;
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:google_sign_in/google_sign_in.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:mocktail/mocktail.dart';
import 'package:pennypilot/src/presentation/providers/theme_provider.dart';
import 'package:pennypilot/src/services/auth_service.dart';
import 'package:pennypilot/src/services/mail_sources.dart';
import 'package:shared_preferences/shared_preferences.dart';

class Google extends Mock implements GoogleSignIn {}

class Account extends Mock implements GoogleSignInAccount {}

class Token extends Mock implements GoogleSignInAuthentication {}

// Route only the test client's dummy credentials to the in-process IMAP fixture.
class LocalClient extends imap.ImapClient {
  final int port;
  LocalClient(this.port)
      : super(defaultResponseTimeout: const Duration(seconds: 3));
  @override
  connectToServer(String host, int port,
      {bool isSecure = true, Duration timeout = const Duration(seconds: 20)}) {
    expect(host, 'imap.gmail.com');
    expect(port, 993);
    expect(isSecure, isTrue);
    return super.connectToServer('127.0.0.1', this.port, isSecure: false);
  }
}

const mime =
    'From: Shop <billing@shop.example>\r\nMessage-ID: <pilot@example.com>\r\nSubject: Receipt\r\nContent-Type: text/plain\r\n\r\nTotal USD 12.50\r\n';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  late Google google;
  late Account user;
  late bool denied;
  var needsConsent = false;
  late int tokenCalls;
  late SharedPreferences prefs;
  setUp(() async {
    SharedPreferences.setMockInitialValues({});
    prefs = await SharedPreferences.getInstance();
    FlutterSecureStorage.setMockInitialValues({});
    google = Google();
    user = Account();
    denied = false;
    tokenCalls = 0;
    final token = Token();
    when(() => token.accessToken).thenReturn('fixture');
    when(() => user.authentication).thenAnswer((_) async {
      tokenCalls++;
      return token;
    });
    when(() => user.email).thenReturn('test@gmail.com');
    when(() => google.currentUser).thenReturn(null);
    when(() => google.signIn()).thenAnswer((_) async => user);
    when(() => google.signInSilently()).thenAnswer((_) async => user);
    when(() => google.signOut()).thenAnswer((_) async => null);
  });
  ProviderContainer scope({int? imapPort}) {
    final c = ProviderContainer(overrides: [
      sharedPreferencesProvider.overrideWithValue(prefs),
      authServiceProvider.overrideWith(() => AuthService(
          google: google,
          imapFactory: (provider) =>
              ImapMailbox(provider, client: LocalClient(imapPort ?? 0)),
          clientFactory: () => MockClient((request) async {
                expect(request.headers['authorization'], 'Bearer fixture');
                if (request.url.path.endsWith('/profile')) {
                  return http.Response(
                      '{"emailAddress":"test@gmail.com"}', 200);
                }
                if (needsConsent) {
                  return http.Response(
                      '{"error":"ACCESS_TOKEN_SCOPE_INSUFFICIENT"}', 403);
                }
                if (denied) {
                  return http.Response('{"error":"accessNotConfigured"}', 403);
                }
                if (request.url.path.endsWith('/messages')) {
                  return http.Response('{"messages":[{"id":"abc"}]}', 200);
                }
                return http.Response(
                    jsonEncode({'raw': base64Url.encode(utf8.encode(mime))}),
                    200);
              })))
    ]);
    addTearDown(c.dispose);
    return c;
  }

  test('Gmail retries after requesting missing read permission', () async {
    needsConsent = true;
    addTearDown(() {
      needsConsent = false;
    });
    when(() => user.clearAuthCache()).thenAnswer((_) async {});
    when(() => google.requestScopes(any())).thenAnswer((_) async {
      needsConsent = false;
      return true;
    });
    final auth = scope().read(authServiceProvider.notifier);
    expect(await auth.connect(MailProvider.gmail), isTrue);
    verify(() => google
            .requestScopes(['https://www.googleapis.com/auth/gmail.readonly']))
        .called(1);
  });

  test(
      'A profile without inbox access is rejected. A fresh sign-in restores receipt access after restart',
      () async {
    final c = scope();
    final auth = c.read(authServiceProvider.notifier);
    denied = true;
    await expectLater(
        auth.connect(MailProvider.gmail), throwsA(isA<MailFailure>()));
    expect(await auth.accounts(), isEmpty);
    when(() => google.currentUser).thenReturn(user);
    denied = false;
    expect(await auth.connect(MailProvider.gmail), isTrue);
    verify(() => google.signOut()).called(1);
    expect(tokenCalls, 2);
    when(() => google.currentUser).thenReturn(null);
    final next = scope().read(authServiceProvider.notifier);
    final account = (await next.accounts()).single;
    final receipt = await next.messages(account).single;
    expect(receipt.body, contains('12.50'));
    expect(tokenCalls, 3);
    verify(() => google.signInSilently()).called(1);
    await next.disconnect(MailProvider.gmail);
    expect(await next.accounts(), isEmpty);
  });
  test('Reject an empty address or normal password before any provider request',
      () async {
    final auth = scope().read(authServiceProvider.notifier);
    for (final pair in [
      ('', 'abcdefghijklmnop'),
      ('test@gmail.com', 'password123!'),
      ('unknown@domain.example', 'abcdefghijklmnop')
    ]) {
      await expectLater(
          auth.connect(MailProvider.gmail, email: pair.$1, password: pair.$2),
          throwsA(isA<MailFailure>()));
    }
    verifyNever(() => google.signIn());
    expect(await auth.accounts(), isEmpty);
  });
  test('Dismissed sign-in leaves no saved connection', () async {
    when(() => google.signIn()).thenAnswer((_) async => null);
    final auth = scope().read(authServiceProvider.notifier);
    expect(await auth.connect(MailProvider.gmail), isFalse);
    expect(await auth.accounts(), isEmpty);
  });
  test(
      'Gmail app password signs in and reads messages using a read-only IMAP session',
      () async {
    final server = await ServerSocket.bind(InternetAddress.loopbackIPv4, 0);
    addTearDown(server.close);
    var examined = 0;
    server.listen((socket) {
      socket.write('* OK Test IMAP4rev1\r\n');
      utf8.decoder.bind(socket).transform(const LineSplitter()).listen((line) {
        final tag = line.split(' ').first;
        if (line.contains(' LOGIN ')) {
          expect(line, contains('abcdefghijklmnop'));
        } else if (line.contains(' EXAMINE ')) {
          examined++;
          socket.write('* 1 EXISTS\r\n* OK [UIDVALIDITY 7] ok\r\n');
        } else if (line.contains(' UID SEARCH ')) {
          socket.write('* SEARCH 42\r\n');
        } else if (line.contains(' UID FETCH ')) {
          expect(line, contains('BODY.PEEK[]'));
          socket
              .write('* 1 FETCH (UID 42 BODY[] {${mime.length}}\r\n$mime)\r\n');
        } else if (line.contains(' LOGOUT')) {
          socket.write('* BYE closing\r\n');
        } else if (line.contains(' CAPABILITY')) {
          socket.write('* CAPABILITY IMAP4rev1\r\n');
        } else {
          fail('Unexpected IMAP command');
        }
        socket.write('$tag OK success\r\n');
      }, onDone: socket.destroy);
    });
    final auth =
        scope(imapPort: server.port).read(authServiceProvider.notifier);
    expect(
        await auth.connect(MailProvider.gmail,
            email: 'test@gmail.com', password: 'abcd efgh ijkl mnop'),
        isTrue);
    final account = (await auth.accounts()).single;
    final message = await auth.messages(account).single;
    expect(message.body, contains('12.50'));
    expect(message.messageId, '<pilot@example.com>');
    expect(examined, 2);
    verifyNever(() => google.signIn());
  });
}
