import 'renewal_settings.dart';
import 'dart:async';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../localization/generated/app_localizations.dart';
import '../providers/app_state_provider.dart';
import '../providers/budget_provider.dart';
import '../providers/ledger_provider.dart';
import '../providers/privacy_provider.dart';
import 'transaction_card.dart';

({double today, double expenses, double income}) ledgerTotals(
    List<Entry> entries, DateTime now, String currency) {
  double today = 0, expenses = 0, income = 0;
  for (final entry in entries) {
    if (entry.currency != currency || !DateUtils.isSameMonth(now, entry.date)) {
      continue;
    }
    if (entry.income) {
      income += entry.amount;
    } else {
      expenses += entry.amount;
      if (DateUtils.isSameDay(now, entry.date)) today += entry.amount;
    }
  }
  return (today: today, expenses: expenses, income: income);
}

class HomePublisher extends ConsumerStatefulWidget {
  final Widget child;
  const HomePublisher({required this.child, super.key});
  @override
  ConsumerState<HomePublisher> createState() => _HomePublisherState();
}

class _HomePublisherState extends ConsumerState<HomePublisher>
    with WidgetsBindingObserver {
  static const channel = MethodChannel('pennypilot/home');
  Timer? rollover;
  Map<String, String>? last;
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    schedule();
  }

  void schedule() {
    rollover?.cancel();
    final now = DateTime.now();
    rollover = Timer(
        DateTime(now.year, now.month, now.day + 1).difference(now), refresh);
  }

  void refresh() {
    if (!mounted) return;
    last = null;
    ref.invalidate(safeToSpendProvider);
    setState(() {});
    schedule();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) refresh();
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    rollover?.cancel();
    super.dispose();
  }

  Future<void> publish(Map<String, String> snapshot) async {
    if (mapEquals(last, snapshot)) return;
    last = snapshot;
    try {
      await channel.invokeMethod<void>('publish', snapshot);
    } on PlatformException {
      last = null;
    } on MissingPluginException {
      last = null;
    }
  }

  @override
  Widget build(BuildContext context) {
    if (kIsWeb || defaultTargetPlatform != TargetPlatform.android) {
      return widget.child;
    }
    ref.watch(renewalScheduler);
    final app = ref.watch(appStateProvider);
    if (!app.hasCompletedOnboarding ||
        ref.watch(isBiometricEnabledProvider) ||
        ref.watch(isSensitiveDataMaskedProvider)) {
      unawaited(publish({}));
      return widget.child;
    }
    final rows = ref.watch(ledgerProvider).asData?.value;
    final budget = ref.watch(safeToSpendProvider).asData?.value;
    final l = AppLocalizations.of(context)!;
    final now = DateTime.now();
    final totals = ledgerTotals(rows ?? [], now, app.currencyCode);
    String amount(double n) => money(context, n, app.currencyCode);
    unawaited(publish({
      'date': now.toIso8601String().substring(0, 10),
      if (rows != null) ...{
        'todayLabel': '${l.today} · ${l.expenses}',
        'todayValue': amount(totals.today),
        'monthLabel': '${l.thisMonth} · ${l.net} · ${app.currencyCode}',
        'monthValue': amount(totals.income - totals.expenses),
        'monthDetail':
            '${l.income}   ${amount(totals.income)}\n${l.expenses}   ${amount(totals.expenses)}',
      },
      'budgetLabel': l.safeToday,
      if (budget != null && budget.isBudgetSet && budget.totalLimit > 0) ...{
        'budgetValue': amount(budget.dailySafeAmount),
        'budgetDetail': '${l.budgetLeft}\n${amount(budget.remainingMonthly)}',
        'budgetProgress': (100 * budget.remainingMonthly / budget.totalLimit)
            .clamp(0, 100)
            .round()
            .toString(),
      } else if (budget != null) ...{
        'budgetValue': '—',
        'budgetDetail': l.monthlyBudget,
      },
    }));
    return widget.child;
  }
}
