import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:package_info_plus/package_info_plus.dart';
import 'package:pennypilot/src/app.dart';
import 'package:pennypilot/src/core/parse_amount.dart';
import 'package:pennypilot/src/data/models/subscription_model.dart';
import 'package:pennypilot/src/presentation/providers/budget_provider.dart';
import 'package:pennypilot/src/presentation/providers/currency_provider.dart';
import 'package:pennypilot/src/presentation/providers/data_providers.dart'
    hide budgetServiceProvider;
import 'package:pennypilot/src/presentation/providers/ledger_provider.dart';
import 'package:pennypilot/src/presentation/providers/theme_provider.dart';
import 'package:pennypilot/src/presentation/screens/subscriptions/subscriptions_screen.dart';
import 'package:pennypilot/src/services/budget_service.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'ledger_test.dart' show item;

void main() {
  test('Amounts support comma and decimal keyboards and reject invalid input',
      () {
    expect(parseAmount(' 9,25 '), 9.25);
    expect(parseAmount('9.25'), 9.25);
    for (final input in ['-7', '0', '1,2.0', '1.2.3', 'Infinity', 'NaN', '']) {
      expect(parseAmount(input), isNull);
    }
  });

  final now = DateTime.now();
  final start = DateTime(now.year, now.month);
  final items = [
    item('Oak Street Coffee', start, 12.5),
    item('Weekend market', start, 38, currency: 'EUR'),
    item('Studio payroll', start, 2500, income: true),
    item('Old bookshop', DateTime(now.year, now.month, 0), 35),
  ];
  final bill = SubscriptionModel(
      serviceName: 'Music',
      amount: 120,
      frequency: SubscriptionFrequency.yearly,
      nextRenewalDate: now,
      firstSeenDate: now,
      createdAt: now);

  Future<void> open(WidgetTester tester,
      {bool fresh = false,
      String language = 'en',
      double width = 390,
      bool dark = false}) async {
    tester.view.physicalSize = Size(width, 800);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    PackageInfo.setMockInitialValues(
        appName: 'PennyPilot',
        packageName: 'com.example.pennypilot',
        version: '2.0.0-alpha.2.7',
        buildNumber: '8',
        buildSignature: '');
    SharedPreferences.setMockInitialValues({
      'hasCompletedOnboarding': !fresh,
      'languageCode': language,
      'themeMode': dark ? ThemeMode.dark.index : ThemeMode.light.index
    });
    final prefs = await SharedPreferences.getInstance();
    await tester.pumpWidget(ProviderScope(overrides: [
      sharedPreferencesProvider.overrideWithValue(prefs),
      subscriptionsProvider.overrideWith((_) => Stream.value([bill])),
      merchantRulesProvider.overrideWith((_) => Stream.value([])),
      categoriesProvider.overrideWith((_) => Stream.value([])),
      exchangeRatesProvider
          .overrideWith((_) async => throw Exception('offline')),
      safeToSpendProvider.overrideWith((_) async => SafeToSpendResult(
          isBudgetSet: false, dailySafeAmount: 0, remainingMonthly: 0)),
      ledgerProvider.overrideWithValue(AsyncData(items)),
    ], child: const PennyPilotApp()));
    await tester.pumpAndSettle();
  }

  testWidgets('One-page setup, month browsing, and expense drill-down',
      (tester) async {
    await open(tester, fresh: true);
    await tester.tap(find.text('Get Started'));
    await tester.pumpAndSettle();
    expect(find.text(r'$2,487.50'), findsOneWidget);
    expect(find.text('Weekend market'), findsNothing);
    await tester.tap(find.byTooltip('Previous month'));
    await tester.pumpAndSettle();
    expect(find.text('Old bookshop'), findsOneWidget);
    await tester.tap(find.byTooltip('This month'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Expenses'));
    await tester.pumpAndSettle();
    expect(find.text('Oak Street Coffee'), findsOneWidget);
    expect(find.text('Studio payroll'), findsNothing);
    expect(find.text('Weekend market'), findsNothing);
  });
  testWidgets('Offline entry remains usable with the keyboard open',
      (tester) async {
    await open(tester, width: 320);
    await tester.tap(find.text('Add Entry'));
    await tester.pumpAndSettle();
    tester.view.viewInsets = const FakeViewPadding(bottom: 320);
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextFormField).first, '10,40');
    await tester.tap(find.text('Income').last);
    await tester.pumpAndSettle();
    expect(find.text('Save Transaction').hitTestable(), findsOneWidget);
    expect(find.text('10,40'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });
  testWidgets('Merchant suggestions follow typing until a category is picked',
      (tester) async {
    await open(tester, width: 320);
    await tester.tap(find.text('Add Entry'));
    await tester.pumpAndSettle();
    final merchant = find.byType(TextFormField).at(1);
    await tester.enterText(merchant, 'netFLIX');
    await tester.pumpAndSettle();
    expect(find.text('Entertainment & Subscriptions'), findsOneWidget);
    await tester.enterText(merchant, 'Uber');
    await tester.pumpAndSettle();
    expect(find.text('Transportation'), findsOneWidget);
    await tester.tap(find.text('Transportation'));
    await tester.pumpAndSettle();
    expect(find.byIcon(Icons.check_rounded), findsWidgets);
    await tester.enterText(find.byType(TextField).last, 'shop');
    await tester.pumpAndSettle();
    await tester.tap(find.text('Shopping'));
    await tester.pumpAndSettle();
    await tester.enterText(merchant, 'Uber Eats');
    await tester.pumpAndSettle();
    expect(find.text('Shopping'), findsOneWidget);
    expect(find.text('Suggested category'), findsNothing);
    expect(tester.takeException(), isNull);
  });
  testWidgets('Insights excludes income and drills down to one spending day',
      (tester) async {
    await open(tester);
    await tester.tap(find.text('Insights'));
    await tester.pumpAndSettle();
    expect(find.text(r'$12.50'), findsWidgets);
    expect(find.text('Studio payroll'), findsNothing);
    await tester.tap(find.text('1'));
    await tester.pumpAndSettle();
    expect(find.text('Oak Street Coffee'), findsOneWidget);
    expect(find.text('Weekend market'), findsNothing);
    expect(find.text('Studio payroll'), findsNothing);
  });

  testWidgets('Language, compact navigation and annual bill estimate',
      (tester) async {
    await open(tester, width: 320, language: 'de');
    expect(find.text('Start'), findsOneWidget);
    await tester.tap(find.text('Abos').last);
    await tester.pumpAndSettle();
    expect(find.text('Music'), findsOneWidget);
    expect(monthlyBills([bill]), {'USD': 10});
    expect(tester.takeException(), isNull);
  });

  testWidgets('Currency selection and tab state survive returning home',
      (tester) async {
    await open(tester, dark: true);
    await tester.tap(find.text('EUR'));
    await tester.pumpAndSettle();
    expect(find.text('Weekend market'), findsOneWidget);
    expect(find.text('Studio payroll'), findsNothing);
    await tester.tap(find.text('Activity'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Home'));
    await tester.pumpAndSettle();
    expect(find.text('Weekend market'), findsOneWidget);
    expect(find.text('Studio payroll'), findsNothing);
  });
  for (final language in ['fr', 'el']) {
    testWidgets('Narrow phone layout in $language', (tester) async {
      await open(tester, width: 320, language: language);
      expect(find.text('Oak Street Coffee'), findsOneWidget);
      await tester.tap(find.byIcon(Icons.bar_chart_outlined));
      await tester.pumpAndSettle();
      expect(find.text('1'), findsOneWidget);
      expect(tester.takeException(), isNull);
    });
  }
}
