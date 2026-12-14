import '../../core/parse_amount.dart';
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

Future<void> editMonthlyBudget(BuildContext context, WidgetRef ref) async {
  final service = ref.read(budgetServiceProvider);
  final code = ref.read(appStateProvider).currencyCode;
  final l = AppLocalizations.of(context)!;
  try {
    final budget = await service.getBudget(null);
    if (!context.mounted) return;
    String input =
        budget?.currency == code ? budget!.limitAmount.toStringAsFixed(2) : '';
    final value = await showDialog<double>(
        context: context,
        builder: (ctx) => StatefulBuilder(builder: (ctx, refresh) {
              final amount = parseAmount(input);
              return AlertDialog(
                  scrollable: true,
                  title: Text(l.monthlyBudget),
                  content: Column(
                      mainAxisSize: MainAxisSize.min,
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        if (budget != null && budget.currency != code)
                          Text('This replaces your ${budget.currency} budget.'),
                        const Text(
                            'Your daily allowance accounts for expenses and upcoming bills in this currency.'),
                        const SizedBox(height: 16),
                        TextFormField(
                            autofocus: true,
                            initialValue: input,
                            keyboardType: const TextInputType.numberWithOptions(
                                decimal: true),
                            onChanged: (v) => refresh(() => input = v),
                            decoration: InputDecoration(
                                labelText: l.amount,
                                suffixText: code,
                                errorText: input.isNotEmpty && amount == null
                                    ? l.invalidAmount
                                    : null)),
                      ]),
                  actions: [
                    if (budget != null)
                      TextButton(
                          onPressed: () => Navigator.pop(ctx, 0.0),
                          child: Text(MaterialLocalizations.of(ctx)
                              .deleteButtonTooltip)),
                    TextButton(
                        onPressed: () => Navigator.pop(ctx),
                        child: Text(
                            MaterialLocalizations.of(ctx).cancelButtonLabel)),
                    FilledButton(
                        onPressed: amount == null
                            ? null
                            : () => Navigator.pop(ctx, amount),
                        child: Text(
                            MaterialLocalizations.of(ctx).saveButtonLabel)),
                  ]);
            }));
    if (value == null) return;
    if (value == 0) {
      await service.removeMonthlyBudget();
    } else {
      await service.setBudget(limitAmount: value, currency: code);
    }
    if (context.mounted) ref.invalidate(safeToSpendProvider);
  } catch (_) {
    if (context.mounted) {
      ScaffoldMessenger.of(context)
          .showSnackBar(SnackBar(content: Text(l.entryFailed)));
    }
  }
}
