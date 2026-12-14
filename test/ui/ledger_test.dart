import 'package:pennypilot/src/data/database/app_database.dart' as db;
import 'package:pennypilot/src/core/theme/app_theme.dart';
import 'package:pennypilot/src/presentation/widgets/categories_scroller.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:pennypilot/src/data/models/transaction_model.dart';
import 'package:pennypilot/src/localization/generated/app_localizations.dart';
import 'package:pennypilot/src/presentation/providers/ledger_provider.dart';
import 'package:pennypilot/src/presentation/screens/transactions/transactions_screen.dart';

Entry item(String name, DateTime date, double amount,
        {bool income = false, String currency = 'USD'}) =>
    Entry.local(
        TransactionModel()
          ..merchantName = name
          ..date = date
          ..amount = amount
          ..currency = currency
          ..kind = income ? TransactionKind.income : TransactionKind.expense
          ..category = income ? 'Salary' : 'Dining'
          ..notes = 'Lunch',
        null);

void main() {
  final rows = [
    item('Cafe', DateTime(2024, 2, 29, 23, 59), 12.5),
    item('Payroll', DateTime(2024, 2, 1), 10, income: true),
    item('Market', DateTime(2024, 1, 31), 40),
    item('Bakery', DateTime(2024, 2, 2), 9, currency: 'EUR'),
  ];

  test('Store-local IDs cannot alias transactions or categories', () {
    final local = item('Cafe', DateTime(2024, 2, 4), 20).model!
      ..id = 1
      ..categoryId = 1;
    final scan = db.Transaction(
        id: 1,
        categoryId: 1,
        merchantName: 'Rail',
        amount: 12,
        date: DateTime(2024, 2, 6),
        isSubscription: false,
        kind: 1,
        origin: 0,
        isRecurring: false,
        extractionConfidence: 100,
        hasLineItems: false,
        currency: 'USD',
        userVerified: true,
        hasSplits: false,
        isManuallyEdited: false,
        createdAt: DateTime(2024, 2, 6));
    final entries = mergeEntries([local], [scan], {1: 'Dining'}, {1: 'Travel'});
    expect(entries.map((t) => t.category), ['Travel', 'Dining']);
    expect(entries.first.model, isNull);
    expect(entries.first.receipt, same(scan));
    expect(entries.last.model, same(local));
    expect(Totals.group(entries)['USD']!.expenses, 32);
  });

  test('Calendar range includes both endpoints and keeps currencies separate',
      () {
    final month = selectEntries(rows, range: calendarMonth(DateTime(2024, 2)));
    final totals = Totals.group(month);
    expect(totals['USD']!.net, -2.5);
    expect(totals['EUR']!.expenses, 9);
    expect(totals['USD']!.byCategory, {'Dining': 12.5});
  });
  test('Search combines merchant, category, notes and amount with filters', () {
    expect(
        selectEntries(rows, query: '  caFE  Dining lunch 12.5 ', income: false),
        [rows.first]);
    expect(
        selectEntries(rows, category: 'Dining', currency: 'EUR'), [rows.last]);
    expect(selectEntries(rows, order: OrderBy.amount).first.merchant, 'Market');
    expect(rows.first.merchant, 'Cafe');
  });
  testWidgets('Search, filter and clear on a narrow phone', (tester) async {
    tester.view.physicalSize = const Size(320, 700);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(ProviderScope(
        overrides: [
          ledgerProvider.overrideWithValue(AsyncData(rows.take(2).toList())),
        ],
        child: MaterialApp(
            localizationsDelegates: AppLocalizations.localizationsDelegates,
            supportedLocales: AppLocalizations.supportedLocales,
            home: const TransactionsScreen())));
    await tester.pumpAndSettle();
    expect(find.text('Cafe'), findsOneWidget);
    await tester.tap(find.text('Income').first);
    await tester.pumpAndSettle();
    expect(find.text('Cafe'), findsNothing);
    await tester.tap(find.byIcon(Icons.search));
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextField), 'cafe');
    await tester.pumpAndSettle();
    expect(find.text('No Matches'), findsOneWidget);
    await tester.tap(find.text('Clear Filters'));
    await tester.pumpAndSettle();
    expect(find.text('Cafe'), findsOneWidget);
    expect(find.text('Payroll'), findsOneWidget);
  });

  testWidgets('A category opens only its expenses for that month and currency',
      (tester) async {
    final dynamic = ColorScheme.fromSeed(
        seedColor: Colors.deepOrange, brightness: Brightness.dark);
    final theme = AppTheme.darkTheme(dynamic);
    expect(theme.colorScheme.surfaceContainerLow, dynamic.surfaceContainerLow);
    tester.view.physicalSize = const Size(360, 780);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    final range = calendarMonth(DateTime(2024, 2));
    await tester.pumpWidget(ProviderScope(
        overrides: [
          ledgerProvider.overrideWithValue(AsyncData(rows)),
        ],
        child: MaterialApp(
            theme: theme,
            localizationsDelegates: AppLocalizations.localizationsDelegates,
            supportedLocales: AppLocalizations.supportedLocales,
            home: Scaffold(
                body: CategoryBreakdown(
                    entries: selectEntries(rows, range: range),
                    range: range)))));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Dining').first);
    await tester.pumpAndSettle();
    expect(find.text('Cafe'), findsOneWidget);
    expect(find.text('Payroll'), findsNothing);
    expect(find.text('Market'), findsNothing);
    expect(find.text('Bakery'), findsNothing);
    expect(find.text('-\$12.50'), findsWidgets);
  });
}
