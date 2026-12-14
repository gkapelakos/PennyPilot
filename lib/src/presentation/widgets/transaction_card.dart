import 'category_symbol.dart';
import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import '../../localization/generated/app_localizations.dart';
import '../providers/ledger_provider.dart';
import '../screens/transactions/transaction_details_screen.dart';
import '../screens/transactions/add_transaction_sheet.dart';

String money(BuildContext context, double amount, String code) =>
    NumberFormat.simpleCurrency(
            locale: Localizations.localeOf(context).toString(), name: code)
        .format(amount);

class TransactionCard extends StatelessWidget {
  final Entry entry;
  final bool showDate;
  const TransactionCard({super.key, required this.entry, this.showDate = true});

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final date = MaterialLocalizations.of(context).formatMediumDate(entry.date);
    final amount = money(
        context, entry.income ? entry.amount : -entry.amount, entry.currency);
    final category = entry.category ?? AppLocalizations.of(context)!.other;
    return ListTile(
      contentPadding: const EdgeInsets.symmetric(horizontal: 2, vertical: 1),
      leading: CategorySymbol(category, income: entry.income),
      titleTextStyle: theme.textTheme.titleMedium,
      subtitleTextStyle:
          theme.textTheme.bodySmall?.copyWith(color: scheme.onSurfaceVariant),
      title: Text(entry.merchant, maxLines: 1, overflow: TextOverflow.ellipsis),
      subtitle: Text(showDate ? '$category · $date' : category,
          maxLines: 1, overflow: TextOverflow.ellipsis),
      trailing: ConstrainedBox(
        constraints:
            BoxConstraints(maxWidth: MediaQuery.sizeOf(context).width * .34),
        child: FittedBox(
            fit: BoxFit.scaleDown,
            child: Text(amount,
                style: theme.textTheme.titleMedium?.copyWith(
                  color: entry.income ? scheme.primary : scheme.onSurface,
                  fontFeatures: const [FontFeature.tabularFigures()],
                ))),
      ),
      onTap: () {
        final model = entry.model;
        if (model != null) {
          Navigator.push(
              context,
              MaterialPageRoute(
                  builder: (_) =>
                      TransactionDetailsScreen(transaction: model)));
          return;
        }
        showModalBottomSheet<void>(
            context: context,
            showDragHandle: true,
            useSafeArea: true,
            builder: (context) => SafeArea(
                  child: SingleChildScrollView(
                      padding: const EdgeInsets.fromLTRB(24, 0, 24, 32),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(entry.merchant,
                              style: theme.textTheme.headlineSmall),
                          const SizedBox(height: 8),
                          Text(
                              '$category · ${MaterialLocalizations.of(context).formatFullDate(entry.date)}'),
                          const SizedBox(height: 20),
                          Text('$amount ${entry.currency}',
                              style: theme.textTheme.headlineMedium),
                          if (entry.notes?.isNotEmpty == true)
                            Text(entry.notes!),
                        ],
                      )),
                ));
      },
    );
  }
}

class AddEntryButton extends StatelessWidget {
  final DateTime? initialDate;
  final String? currency;
  const AddEntryButton({super.key, this.initialDate, this.currency});
  @override
  Widget build(BuildContext context) => FilledButton.icon(
        style: FilledButton.styleFrom(
            padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 15)),
        icon: const Icon(Icons.add),
        label: Text(AppLocalizations.of(context)!.addEntry),
        onPressed: () => showModalBottomSheet<void>(
            context: context,
            useRootNavigator: true,
            isScrollControlled: true,
            useSafeArea: true,
            builder: (_) => AddTransactionSheet(
                initialDate: initialDate, currency: currency)),
      );
}
