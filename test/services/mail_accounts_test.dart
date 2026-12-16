import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:pennypilot/src/localization/generated/app_localizations.dart';
import 'package:pennypilot/src/presentation/providers/theme_provider.dart';
import 'package:pennypilot/src/presentation/screens/auth/connect_email_screen.dart';
import 'package:pennypilot/src/services/auth_service.dart';
import 'package:pennypilot/src/services/mail_sources.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  Future<ProviderContainer> container({bool offline = false}) async {
    SharedPreferences.setMockInitialValues({'isLocalOnlyMode': offline});
    final prefs = await SharedPreferences.getInstance();
    final scope = ProviderContainer(
        overrides: [sharedPreferencesProvider.overrideWithValue(prefs)]);
    addTearDown(scope.dispose);
    return scope;
  }

  setUp(() {
    FlutterSecureStorage.setMockInitialValues({
      'mail.v1.icloud': jsonEncode(
          {'address': 'sample@icloud.com', 'secret': 'test-test-test-test'})
    });
  });
  test(
      'Last scan survives a fresh provider container and disconnect clears credentials',
      () async {
    final scope = await container();
    final account = (await scope.read(authServiceProvider.future)).single;
    expect(account.lastSync, isNull);
    await scope.read(authServiceProvider.notifier).synced(account);
    final second = await container();
    final restored = (await second.read(authServiceProvider.future)).single;
    expect(restored.address, 'sample@icloud.com');
    expect(restored.lastSync, isNotNull);
    await second
        .read(authServiceProvider.notifier)
        .disconnect(MailProvider.icloud);
    expect(
        await const FlutterSecureStorage().read(key: 'mail.v1.icloud'), isNull);
    expect(await second.read(authServiceProvider.future), isEmpty);
  });
  test(
      'Local-only mode blocks all provider connections before launching sign-in',
      () async {
    final scope = await container(offline: true);
    final auth = scope.read(authServiceProvider.notifier);
    for (final provider in MailProvider.values) {
      await expectLater(auth.connect(provider), throwsA(isA<MailFailure>()));
    }
  });
  testWidgets(
      'Account management restores addresses and confirms disconnect on a narrow phone',
      (tester) async {
    tester.view.physicalSize = const Size(320, 700);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    final scope = await container();
    await tester.pumpWidget(UncontrolledProviderScope(
        container: scope,
        child: const MaterialApp(
            localizationsDelegates: AppLocalizations.localizationsDelegates,
            supportedLocales: AppLocalizations.supportedLocales,
            home: ConnectEmailScreen())));
    await tester.pumpAndSettle();
    expect(find.textContaining('sample@icloud.com'), findsOneWidget);
    if (outlookClientId.isEmpty) {
      expect(find.textContaining('Tap to use your Microsoft app registration'),
          findsOneWidget);
    }
    await tester.ensureVisible(find.byTooltip('Disconnect'));
    await tester.pumpAndSettle();
    await tester.tap(find.byTooltip('Disconnect'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Disconnect'));
    await tester.pumpAndSettle();
    expect(find.text('Connect iCloud'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });
}
