import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:pennypilot/src/presentation/providers/ledger_provider.dart';
import 'package:pennypilot/src/presentation/providers/subscriptions_provider.dart';
import 'package:pennypilot/src/presentation/widgets/transaction_shimmer.dart';
import 'package:pennypilot/src/presentation/widgets/categories_scroller.dart';
import 'package:pennypilot/src/presentation/widgets/safe_to_spend.dart';
import 'package:pennypilot/src/presentation/widgets/spending_pulse_chart.dart';
import 'package:pennypilot/src/presentation/widgets/spending_summary_card.dart';
import 'package:pennypilot/src/presentation/providers/app_state_provider.dart';
import 'package:pennypilot/src/localization/generated/app_localizations.dart';
import 'package:pennypilot/src/presentation/widgets/transaction_card.dart';
import 'package:pennypilot/src/presentation/widgets/amount_display.dart';

class OverviewTab extends ConsumerWidget {
  final bool isDemoMode;

  const OverviewTab({super.key, this.isDemoMode = false});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final ledger = ref.watch(ledgerProvider);
    final activeSubscriptionsAsync = ref.watch(subscriptionsProvider);
    final l10n = AppLocalizations.of(context)!;
    final theme = Theme.of(context);

    return Scaffold(
      body: CustomScrollView(
        slivers: [
          SliverAppBar(
            title: Text(l10n.overview),
            actions: [
              if (isDemoMode)
                Padding(
                  padding: const EdgeInsets.only(right: 8.0),
                  child: Chip(
                    label: Text(l10n.demo),
                    visualDensity: VisualDensity.compact,
                    backgroundColor: theme.colorScheme.tertiaryContainer,
                    labelStyle:
                        TextStyle(color: theme.colorScheme.onTertiaryContainer),
                  ),
                ),
            ],
          ),
          SliverPadding(
            padding: const EdgeInsets.symmetric(horizontal: 16.0),
            sliver: SliverList(
              delegate: SliverChildListDelegate([
                const SizedBox(height: 8),
                ledger.when(
                  data: (entries) {
                    final range = calendarMonth(DateTime.now());
                    final month = selectEntries(entries, range: range);
                    return Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          SpendingSummaryCard(
                              entries: month,
                              period: MaterialLocalizations.of(context)
                                  .formatMonthYear(range.start),
                              fallbackCurrency:
                                  ref.watch(appStateProvider).currencyCode),
                          const SizedBox(height: 12),
                          const SafeToSpend(),
                          const SizedBox(height: 18),
                          _sectionHeader(context, l10n.recentTransactions,
                              trailing: TextButton(
                                  onPressed: () => context.go('/transactions'),
                                  child: Text(l10n.viewAll))),
                          if (entries.isEmpty)
                            const Center(child: AddEntryButton()),
                          for (final entry in entries.take(3))
                            TransactionCard(entry: entry),
                          CategoryBreakdown(entries: month, range: range),
                          if (entries.isNotEmpty) ...[
                            const SizedBox(height: 28),
                            _sectionHeader(context,
                                '${l10n.spendingPulse} · ${ref.watch(appStateProvider).currencyCode}'),
                            const SizedBox(height: 8),
                            const SpendingPulseChart(),
                          ],
                        ]);
                  },
                  loading: () => const TransactionShimmer(),
                  error: (_, __) => Text(l10n.failedToLoad),
                ),
                const SizedBox(height: 40),
                _sectionHeader(
                  context,
                  l10n.upcomingSubscriptions,
                  trailing: TextButton(
                    onPressed: () => context.go('/subscriptions'),
                    child: Text(l10n.viewAll),
                  ),
                ),
                const SizedBox(height: 12),
                activeSubscriptionsAsync.when(
                  data: (subscriptions) {
                    if (subscriptions.isEmpty) {
                      return _buildEmptyStateCard(
                        context,
                        icon: Icons.subscriptions_outlined,
                        message: l10n.noActiveSubscriptions,
                      );
                    }
                    final topSubs = subscriptions.take(3).toList();
                    return _buildListCard(
                      context,
                      topSubs.map((s) {
                        final daysUntil = s.nextRenewalDate
                                .difference(DateTime.now())
                                .inDays +
                            1;
                        return ListTile(
                          leading: Container(
                            padding: const EdgeInsets.all(8),
                            decoration: BoxDecoration(
                              color: theme.colorScheme.primaryContainer
                                  .withAlpha(51),
                              borderRadius: BorderRadius.circular(12),
                            ),
                            child: Icon(Icons.event_repeat,
                                size: 20, color: theme.colorScheme.primary),
                          ),
                          title: Text(s.serviceName,
                              style: theme.textTheme.titleSmall
                                  ?.copyWith(fontWeight: FontWeight.bold)),
                          subtitle: Text(l10n
                              .renewingInDays(daysUntil > 0 ? daysUntil : 0)),
                          trailing: AmountDisplay(
                            amount: s.amount,
                            style: theme.textTheme.titleMedium?.copyWith(
                              color: theme.colorScheme.primary,
                              fontWeight: FontWeight.bold,
                            ),
                          ),
                        );
                      }).toList(),
                    );
                  },
                  loading: () => const TransactionShimmer(),
                  error: (e, s) =>
                      Text(l10n.errorLoadingSubscriptions(e.toString())),
                ),
                const SizedBox(height: 100), // Space for FAB
              ]),
            ),
          ),
        ],
      ),
    );
  }

  Widget _sectionHeader(BuildContext context, String title,
      {Widget? trailing}) {
    final theme = Theme.of(context);
    return Padding(
      padding: const EdgeInsets.only(top: 2),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.center,
        children: [
          Expanded(
            child: Text(
              title,
              style: theme.textTheme.titleLarge?.copyWith(
                fontWeight: FontWeight.w600,
                letterSpacing: -0.35,
              ),
            ),
          ),
          if (trailing != null) trailing,
        ],
      ),
    );
  }

  Widget _buildListCard(BuildContext context, List<Widget> children) {
    return Card(
      elevation: 0,
      color: Theme.of(context).colorScheme.surfaceContainerLow,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(24),
        side: BorderSide(
            color: Theme.of(context).colorScheme.outlineVariant.withAlpha(51)),
      ),
      child: Column(
        children: children,
      ),
    );
  }

  Widget _buildEmptyStateCard(BuildContext context,
      {required IconData icon, required String message}) {
    return Card(
      elevation: 0,
      color: Theme.of(context).colorScheme.surfaceContainerLow,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(24),
        side: BorderSide(
            color: Theme.of(context).colorScheme.outlineVariant.withAlpha(51)),
      ),
      child: Padding(
        padding: const EdgeInsets.all(24.0),
        child: Column(
          children: [
            Icon(icon,
                color: Theme.of(context)
                    .colorScheme
                    .onSurfaceVariant
                    .withAlpha(128),
                size: 32),
            const SizedBox(height: 12),
            Text(message,
                textAlign: TextAlign.center,
                style: Theme.of(context).textTheme.bodyMedium),
          ],
        ),
      ),
    );
  }
}
