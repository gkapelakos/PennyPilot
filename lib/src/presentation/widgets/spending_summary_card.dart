import 'package:flutter/material.dart';
import '../../localization/generated/app_localizations.dart';
import '../providers/ledger_provider.dart';
import 'transaction_card.dart';

class SpendingSummaryCard extends StatelessWidget {
  final List<Entry> entries;
  final String? period;
  final String? fallbackCurrency;
  const SpendingSummaryCard(
      {super.key, required this.entries, this.period, this.fallbackCurrency});

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    final l = AppLocalizations.of(context)!;
    final groups = Totals.group(entries);
    if (groups.isEmpty && fallbackCurrency != null) {
      groups[fallbackCurrency!] = Totals();
    }
    return Column(spacing: 8, children: [
      for (final group in groups.entries)
        Container(
          width: double.infinity,
          decoration: BoxDecoration(
              color: colors.surfaceContainerLow,
              borderRadius: BorderRadius.circular(24)),
          padding: const EdgeInsets.all(20),
          child:
              Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text([if (period != null) period, l.net, group.key].join(' · '),
                style: theme.textTheme.labelLarge
                    ?.copyWith(color: colors.onSurfaceVariant)),
            FittedBox(
                fit: BoxFit.scaleDown,
                child: Text(money(context, group.value.net, group.key),
                    style: theme.textTheme.headlineLarge?.copyWith(
                        color:
                            group.value.net < 0 ? colors.error : colors.primary,
                        fontWeight: FontWeight.w500))),
            const SizedBox(height: 16),
            Row(spacing: 12, children: [
              for (final flow in [
                (l.income, group.value.income),
                (l.expenses, group.value.expenses)
              ])
                Expanded(
                    child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                      Text(flow.$1,
                          style: theme.textTheme.labelMedium
                              ?.copyWith(color: colors.onSurfaceVariant)),
                      FittedBox(
                          fit: BoxFit.scaleDown,
                          child: Text(money(context, flow.$2, group.key),
                              style: theme.textTheme.titleMedium)),
                    ])),
            ]),
          ]),
        ),
    ]);
  }
}
