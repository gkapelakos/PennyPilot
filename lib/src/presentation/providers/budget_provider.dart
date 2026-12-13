import 'app_state_provider.dart';
import 'ledger_provider.dart';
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
  final entries = ref.watch(ledgerProvider).requireValue;
  final expenses = selectEntries(entries,
      income: false, currency: code, range: calendarMonth(DateTime.now()));
  return service.calculateSafeToSpend(
      currency: code,
      monthlyExpenses: expenses.fold<double>(0, (sum, t) => sum + t.amount));
});
