import 'category_symbol.dart';
import 'package:flutter/material.dart';
import '../../localization/generated/app_localizations.dart';
import '../providers/ledger_provider.dart';
import '../screens/transactions/transactions_screen.dart';
import 'transaction_card.dart';

class CategoryBreakdown extends StatelessWidget {
  final List<Entry> entries;
  final DateTimeRange range;
  const CategoryBreakdown(
      {super.key, required this.entries, required this.range});

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final l = AppLocalizations.of(context)!;
    final groups = Totals.group(entries);
    return Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      for (final group in groups.entries)
        if (group.value.expenses > 0) ...[
          const SizedBox(height: 28),
          Text('${l.spendingByCategory} · ${group.key}',
              style: theme.textTheme.titleMedium),
          const SizedBox(height: 8),
          for (final item
              in (group.value.byCategory.entries.toList()
                ..sort((a, b) => b.value.compareTo(a.value))))
            InkWell(
              borderRadius: BorderRadius.circular(12),
              onTap: () => Navigator.push(
                  context,
                  MaterialPageRoute(
                      builder: (_) => TransactionsScreen(
                          range: range,
                          category: item.key,
                          currency: group.key))),
              child: Padding(
                  padding:
                      const EdgeInsets.symmetric(vertical: 12, horizontal: 4),
                  child: Column(children: [
                    Row(children: [
                      CategorySymbol(item.key),
                      const SizedBox(width: 12),
                      Expanded(
                          child: Text(item.key.isEmpty ? l.other : item.key,
                              style: theme.textTheme.bodyLarge)),
                      Text(money(context, item.value, group.key),
                          style: theme.textTheme.titleSmall),
                      const Icon(Icons.chevron_right, size: 18),
                    ]),
                    const SizedBox(height: 8),
                    LinearProgressIndicator(
                        color: categorySymbol(item.key).$2,
                        value: (item.value / group.value.expenses).clamp(0, 1),
                        borderRadius: BorderRadius.circular(4)),
                  ])),
            ),
        ]
    ]);
  }
}
