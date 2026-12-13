import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../providers/budget_provider.dart';
import '../providers/app_state_provider.dart';
import 'transaction_card.dart';
import '../../localization/generated/app_localizations.dart';

class SafeToSpend extends ConsumerWidget {
  const SafeToSpend({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final result = ref.watch(safeToSpendProvider).valueOrNull;
    if (result == null || !result.isBudgetSet) return const SizedBox.shrink();
    final currency = ref.watch(appStateProvider).currencyCode;
    final theme = Theme.of(context);
    final strings = AppLocalizations.of(context)!;
    final progress = result.totalLimit > 0
        ? (result.remainingMonthly / result.totalLimit).clamp(0.0, 1.0)
        : 0.0;
    return Padding(
        padding: const EdgeInsets.fromLTRB(4, 8, 4, 0),
        child:
            Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          Wrap(alignment: WrapAlignment.spaceBetween, spacing: 12, children: [
            Text(strings.safeToday, style: theme.textTheme.titleMedium),
            Text(money(context, result.dailySafeAmount, currency),
                style: theme.textTheme.titleMedium),
          ]),
          const SizedBox(height: 10),
          LinearProgressIndicator(
              value: progress, borderRadius: BorderRadius.circular(4)),
          const SizedBox(height: 6),
          Text(
              '${strings.budgetLeft} · ${money(context, result.remainingMonthly, currency)} / ${money(context, result.totalLimit, currency)}',
              style: theme.textTheme.bodySmall),
        ]));
  }
}
