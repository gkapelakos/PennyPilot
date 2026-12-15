import 'app_state_provider.dart';
import 'ledger_provider.dart';
import 'data_providers.dart' show subscriptionsProvider;
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:pennypilot/src/services/budget_service.dart';
import 'package:pennypilot/src/presentation/providers/database_provider.dart';

final budgetServiceProvider = Provider<BudgetService>((ref) {
  final isar = ref.watch(isarProvider);
  return BudgetService(isar);
});

final safeToSpendProvider = FutureProvider<SafeToSpendResult>((ref) async {
  final service = ref.watch(budgetServiceProvider);
  final code = ref.watch(appStateProvider).currencyCode;
  ref.watch(subscriptionsProvider);
  final entries = ref.watch(ledgerProvider).requireValue;
  final budget = await service.getBudget(null);
  if (budget != null && budget.currency != code) {
    return SafeToSpendResult(
        isBudgetSet: false, dailySafeAmount: 0, remainingMonthly: 0);
  }
  final expenses = selectEntries(entries,
      income: false, currency: code, range: calendarMonth(DateTime.now()));
  return service.calculateSafeToSpend(
      currency: code,
      monthlyExpenses: expenses.fold<double>(0, (sum, t) => sum + t.amount));
});
