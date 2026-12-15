import 'package:intl/intl.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import '../../../data/models/subscription_model.dart';
import '../../../localization/generated/app_localizations.dart';
import '../../../services/subscription_intelligence_service.dart';
import '../../providers/data_providers.dart';
import '../../widgets/pilot_art.dart';
import '../../widgets/transaction_card.dart';
import 'add_subscription_sheet.dart';
import 'subscription_details_screen.dart';

Map<String, double> monthlyBills(Iterable<SubscriptionModel> items) {
  final totals = <String, double>{};
  for (final s in items) {
    if (s.lifecycleState != SubscriptionLifecycleState.active ||
        s.frequency == SubscriptionFrequency.unknown) {
      continue;
    }
    final cost =
        SubscriptionIntelligenceService.monthlyCost(s.amount, s.frequency);
    totals[s.currency] = (totals[s.currency] ?? 0) + cost;
  }
  return totals;
}

class SubscriptionsScreen extends ConsumerStatefulWidget {
  const SubscriptionsScreen({super.key});
  @override
  ConsumerState<SubscriptionsScreen> createState() => _SubscriptionsState();
}

class _SubscriptionsState extends ConsumerState<SubscriptionsScreen> {
  SubscriptionLifecycleState? filter;

  void add() => showModalBottomSheet<void>(
      context: context,
      useRootNavigator: true,
      isScrollControlled: true,
      useSafeArea: true,
      builder: (_) => const AddSubscriptionSheet());

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final l = AppLocalizations.of(context)!;
    final labels = <SubscriptionLifecycleState?, String>{
      null: l.all,
      SubscriptionLifecycleState.active: l.active,
      SubscriptionLifecycleState.trial: l.trial,
      SubscriptionLifecycleState.paused: l.paused,
      SubscriptionLifecycleState.ended: l.ended,
    };
    SubscriptionLifecycleState status(SubscriptionModel s) =>
        s.lifecycleState == SubscriptionLifecycleState.cancelled
            ? SubscriptionLifecycleState.ended
            : s.lifecycleState;
    return Scaffold(
        appBar: AppBar(title: Text(l.subscriptions), actions: [
          IconButton(
              tooltip: l.intelligence,
              icon: const Icon(Icons.document_scanner_outlined),
              onPressed: () => context.push('/intelligence')),
          IconButton(
              tooltip: l.addSubscription,
              icon: const Icon(Icons.add),
              onPressed: add),
        ]),
        body: ref.watch(subscriptionsProvider).when(
            loading: () => const Center(child: CircularProgressIndicator()),
            error: (_, __) => Center(child: Text(l.failedToLoad)),
            data: (items) {
              final totals = monthlyBills(items);
              final filtered = items
                  .where((s) => filter == null || status(s) == filter)
                  .toList();
              return Align(
                  alignment: Alignment.topCenter,
                  child: ConstrainedBox(
                      constraints: const BoxConstraints(maxWidth: 720),
                      child: ListView(
                          padding: const EdgeInsets.fromLTRB(20, 12, 20, 36),
                          children: [
                            if (items.isEmpty) ...[
                              const SizedBox(height: 32),
                              const Align(
                                  alignment: Alignment.centerLeft,
                                  child: Icon(Icons.event_repeat_rounded,
                                      size: 40)),
                              const SizedBox(height: 20),
                              Text(l.noSubscriptionsFound,
                                  style: theme.textTheme.headlineSmall),
                              const SizedBox(height: 10),
                              Text(l.noSubscriptionsDescription),
                              const SizedBox(height: 22),
                              FilledButton.icon(
                                  onPressed: add,
                                  icon: const Icon(Icons.add),
                                  label: Text(l.addSubscription)),
                            ] else ...[
                              if (totals.isNotEmpty)
                                Container(
                                    padding: const EdgeInsets.all(20),
                                    decoration: BoxDecoration(
                                        color: pine,
                                        borderRadius:
                                            BorderRadius.circular(20)),
                                    child: Column(
                                        crossAxisAlignment:
                                            CrossAxisAlignment.start,
                                        children: [
                                          Text(
                                              '${l.monthlySpend} · ${l.active}',
                                              style: theme.textTheme.labelLarge
                                                  ?.copyWith(
                                                      color: Colors.white)),
                                          for (final total in totals.entries)
                                            FittedBox(
                                                fit: BoxFit.scaleDown,
                                                child: Text(
                                                    '${money(context, total.value, total.key)} ${total.key}',
                                                    style: theme.textTheme
                                                        .headlineMedium
                                                        ?.copyWith(
                                                            fontWeight:
                                                                FontWeight.w700,
                                                            color: citron))),
                                        ])),
                              const SizedBox(height: 16),
                              SingleChildScrollView(
                                  scrollDirection: Axis.horizontal,
                                  child: Row(spacing: 8, children: [
                                    for (final entry in labels.entries)
                                      ChoiceChip(
                                          label: Text(entry.value),
                                          selected: filter == entry.key,
                                          onSelected: (_) => setState(
                                              () => filter = entry.key))
                                  ])),
                              const SizedBox(height: 14),
                              if (filtered.isEmpty)
                                Text(
                                    l.noFilteredSubscriptions(labels[filter]!)),
                              for (final s in filtered)
                                ListTile(
                                    contentPadding: EdgeInsets.zero,
                                    leading: Container(
                                        width: 46,
                                        height: 52,
                                        alignment: Alignment.center,
                                        decoration: BoxDecoration(
                                            color: theme
                                                .colorScheme.primaryContainer,
                                            borderRadius:
                                                BorderRadius.circular(12)),
                                        child: FittedBox(
                                            fit: BoxFit.scaleDown,
                                            child: Padding(
                                                padding:
                                                    const EdgeInsets.all(5),
                                                child: Column(
                                                    mainAxisSize:
                                                        MainAxisSize.min,
                                                    children: [
                                                      Text(
                                                          DateFormat.MMM(
                                                                  l.localeName)
                                                              .format(s
                                                                  .nextRenewalDate),
                                                          style: theme.textTheme
                                                              .labelMedium),
                                                      Text(
                                                          '${s.nextRenewalDate.day}',
                                                          style: theme.textTheme
                                                              .titleLarge),
                                                    ])))),
                                    title: Text(s.serviceName,
                                        maxLines: 1,
                                        overflow: TextOverflow.ellipsis),
                                    subtitle: Text(s.isZombie
                                        ? l.zombieSubs
                                        : labels[status(s)]!),
                                    trailing: ConstrainedBox(
                                        constraints: BoxConstraints(
                                            maxWidth:
                                                MediaQuery.sizeOf(context).width *
                                                    .33),
                                        child: FittedBox(
                                            fit: BoxFit.scaleDown,
                                            child: Text(money(context, s.amount, s.currency),
                                                style: theme
                                                    .textTheme.titleMedium))),
                                    onTap: () => Navigator.push(context,
                                        MaterialPageRoute(builder: (_) => SubscriptionDetailsScreen(subscription: s)))),
                            ],
                          ])));
            }));
  }
}
