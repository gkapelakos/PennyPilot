import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import '../../../localization/generated/app_localizations.dart';
import '../../providers/app_state_provider.dart';
import '../../providers/data_providers.dart' show subscriptionsProvider;
import '../../providers/ledger_provider.dart';
import '../../providers/email_provider.dart';
import '../../widgets/status_dialogs.dart';
import '../../widgets/safe_to_spend.dart';
import '../../widgets/transaction_card.dart';
import '../../widgets/pilot_art.dart';
import '../../widgets/month_book.dart';
import '../subscriptions/add_subscription_sheet.dart';
import '../subscriptions/subscription_details_screen.dart';
import '../transactions/receipt_scan_screen.dart';
import '../transactions/transactions_screen.dart';
import '../../../data/models/subscription_model.dart';

class OverviewTab extends ConsumerStatefulWidget {
  const OverviewTab({super.key});
  @override
  ConsumerState<OverviewTab> createState() => _OverviewState();
}

enum _Action { addBill, connect, scan }

class _OverviewState extends ConsumerState<OverviewTab> {
  DateTime? selection;
  String? currency;

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context)!;
    final theme = Theme.of(context);
    final today = DateTime.now();
    final range = calendarMonth(selection ?? today);
    final current = range == calendarMonth(today);
    final preferred = ref.watch(appStateProvider).currencyCode;
    final data = ref.watch(ledgerProvider);
    return Scaffold(
        appBar: AppBar(title: const PilotWordmark(), actions: [
          IconButton(
              tooltip: l.settings,
              onPressed: () => context.push('/settings'),
              icon: const Icon(Icons.settings_outlined)),
          PopupMenuButton<_Action>(
              tooltip: l.moreOptions,
              itemBuilder: (_) => [
                    PopupMenuItem(
                        value: _Action.addBill, child: Text(l.addSubscription)),
                    PopupMenuItem(
                        value: _Action.connect, child: Text(l.connectEmail)),
                    PopupMenuItem(
                        value: _Action.scan, child: Text(l.scanEmails)),
                  ],
              onSelected: (action) {
                switch (action) {
                  case _Action.addBill:
                    showModalBottomSheet<void>(
                        context: context,
                        useRootNavigator: true,
                        isScrollControlled: true,
                        useSafeArea: true,
                        builder: (_) => const AddSubscriptionSheet());
                  case _Action.connect:
                    context.push('/connect-email');
                  case _Action.scan:
                    _performEmailScan(context, ref);
                }
              }),
        ]),
        body: Align(
            alignment: Alignment.topCenter,
            child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 720),
                child: ListView(
                    padding: const EdgeInsets.fromLTRB(20, 0, 20, 36),
                    children: [
                      MonthPicker(
                          range: range,
                          onChanged: (date) =>
                              setState(() => selection = date)),
                      data.when(
                          loading: () => const LinearProgressIndicator(),
                          error: (_, __) => Text(l.failedToLoad),
                          data: (all) {
                            final month = selectEntries(all, range: range);
                            final codes = {
                              for (final row in month) row.currency
                            };
                            final code =
                                activeCurrency(codes, currency, preferred);
                            final rows =
                                month.where((e) => e.currency == code).toList();
                            final total = Totals.group(rows)[code] ?? Totals();
                            void showEntries([bool? income]) => Navigator.push(
                                context,
                                MaterialPageRoute(
                                    builder: (_) => TransactionsScreen(
                                        range: range,
                                        currency: code,
                                        income: income)));
                            return Column(
                                crossAxisAlignment: CrossAxisAlignment.stretch,
                                children: [
                                  if (codes.length > 1)
                                    CurrencyTabs(
                                        codes: codes,
                                        code: code,
                                        onSelected: (c) =>
                                            setState(() => currency = c)),
                                  MonthlyStatement(
                                      total: total,
                                      code: code,
                                      onTap: showEntries),
                                  const SizedBox(height: 14),
                                  Row(children: [
                                    Expanded(
                                        child: AddEntryButton(
                                            initialDate:
                                                current ? null : range.end,
                                            currency: code)),
                                    const SizedBox(width: 10),
                                    Expanded(
                                        child: FilledButton.tonalIcon(
                                            style: FilledButton.styleFrom(
                                                backgroundColor: theme
                                                    .colorScheme
                                                    .surfaceContainer,
                                                foregroundColor:
                                                    theme.colorScheme.onSurface,
                                                padding: const EdgeInsets.symmetric(
                                                    horizontal: 8,
                                                    vertical: 15)),
                                            onPressed: () => Navigator.push(
                                                context,
                                                MaterialPageRoute(
                                                    builder: (_) =>
                                                        const ReceiptScanScreen())),
                                            icon: const Icon(
                                                Icons.document_scanner_outlined,
                                                size: 20),
                                            label: Text(l.scanReceipt, textAlign: TextAlign.center))),
                                  ]),
                                  if (current && code == preferred)
                                    const SafeToSpend(),
                                  const SizedBox(height: 22),
                                  if (rows.isEmpty) ...[
                                    Text(l.emptyMonth,
                                        style: theme.textTheme.titleLarge),
                                    const SizedBox(height: 6),
                                    Text(l.startLedger,
                                        style: theme.textTheme.bodyMedium
                                            ?.copyWith(
                                                color: theme.colorScheme
                                                    .onSurfaceVariant)),
                                  ] else ...[
                                    SectionTitle(l.recentTransactions,
                                        onTap: () => showEntries()),
                                    for (final row in rows.take(4))
                                      TransactionCard(entry: row),
                                  ],
                                ]);
                          }),
                      if (current) ...[
                        const SizedBox(height: 24),
                        ref.watch(subscriptionsProvider).when(
                            loading: () => const LinearProgressIndicator(),
                            error: (_, __) => Text(l.failedToLoad),
                            data: (items) {
                              final bills = items
                                  .where((s) =>
                                      s.lifecycleState ==
                                          SubscriptionLifecycleState.active ||
                                      s.lifecycleState ==
                                          SubscriptionLifecycleState.trial)
                                  .take(3);
                              if (bills.isEmpty) {
                                return OutlinedButton.icon(
                                    onPressed: () => showModalBottomSheet<void>(
                                        context: context,
                                        useRootNavigator: true,
                                        isScrollControlled: true,
                                        useSafeArea: true,
                                        builder: (_) =>
                                            const AddSubscriptionSheet()),
                                    icon:
                                        const Icon(Icons.event_repeat_rounded),
                                    label: Text(l.addSubscription));
                              }
                              return Column(children: [
                                SectionTitle(l.nextBills,
                                    onTap: () => context.go('/subscriptions')),
                                for (final bill in bills)
                                  ListTile(
                                      contentPadding: EdgeInsets.zero,
                                      leading: const Icon(
                                          Icons.event_repeat_rounded),
                                      title: Text(bill.serviceName,
                                          maxLines: 1,
                                          overflow: TextOverflow.ellipsis),
                                      subtitle: Text(
                                          MaterialLocalizations.of(context)
                                              .formatMediumDate(
                                                  bill.nextRenewalDate)),
                                      trailing:
                                          Text(money(context, bill.amount, bill.currency),
                                              style:
                                                  theme.textTheme.titleMedium),
                                      onTap: () => Navigator.push(
                                          context,
                                          MaterialPageRoute(
                                              builder: (_) =>
                                                  SubscriptionDetailsScreen(
                                                      subscription: bill)))),
                              ]);
                            })
                      ]
                    ]))));
  }

  Future<void> _performEmailScan(BuildContext context, WidgetRef ref) async {
    final l10n = AppLocalizations.of(context)!;
    try {
      showDialog(
        useRootNavigator: false,
        context: context,
        barrierDismissible: false,
        builder: (context) => const ScanningDialog(),
      );

      final count = await ref.read(emailServiceProvider).scanEmails();

      if (context.mounted) {
        Navigator.of(context).pop();
        showDialog(
          context: context,
          builder: (context) => SuccessDialog(count: count),
        );
      }
    } catch (e) {
      if (context.mounted) {
        Navigator.of(context).pop();
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(l10n.errorScanning(e.toString())),
            backgroundColor: Theme.of(context).colorScheme.error,
          ),
        );
      }
    }
  }
}
