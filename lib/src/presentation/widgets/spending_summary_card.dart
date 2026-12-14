import 'package:flutter/material.dart';
import '../../localization/generated/app_localizations.dart';
import '../providers/ledger_provider.dart';
import 'transaction_card.dart';

class SpendingSummaryCard extends StatelessWidget {
  final List<Entry> entries;
  const SpendingSummaryCard({super.key, required this.entries});

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final l = AppLocalizations.of(context)!;
    final groups = Totals.group(entries);
    return Column(spacing: 8, children: [
      for (final group in groups.entries)
        Container(
            decoration: BoxDecoration(
                color: theme.colorScheme.surfaceContainer,
                borderRadius: BorderRadius.circular(14)),
            padding: const EdgeInsets.symmetric(vertical: 14, horizontal: 12),
            child: Row(spacing: 6, children: [
              for (final flow in [
                (l.income, group.value.income),
                (l.expenses, group.value.expenses),
                ('${l.net} · ${group.key}', group.value.net)
              ])
                Expanded(
                    child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                      Text(flow.$1,
                          style: theme.textTheme.labelMedium?.copyWith(
                              color: theme.colorScheme.onSurfaceVariant)),
                      FittedBox(
                          fit: BoxFit.scaleDown,
                          child: Text(money(context, flow.$2, group.key),
                              style: theme.textTheme.titleSmall)),
                    ])),
            ]))
    ]);
  }
}
