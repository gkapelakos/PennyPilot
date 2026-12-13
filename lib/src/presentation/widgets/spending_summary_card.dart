import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';
import 'package:pennypilot/src/presentation/providers/transactions_provider.dart';
import 'package:pennypilot/src/presentation/providers/app_state_provider.dart';

class SpendingSummaryCard extends ConsumerWidget {
  const SpendingSummaryCard({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final transactionsAsync = ref.watch(recentTransactionsProvider);
    final currencyCode = ref.watch(appStateProvider).currencyCode;
    final currencyFormat = NumberFormat.simpleCurrency(name: currencyCode, decimalDigits: 2);
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;

    return transactionsAsync.when(
      data: (transactions) {
        final totalSpent = transactions.fold<double>(0, (sum, t) => sum + t.amount);
        final monthName = DateFormat.MMMM().format(DateTime.now());

        return Container(
          width: double.infinity,
          decoration: BoxDecoration(
            color: scheme.primary,
            borderRadius: BorderRadius.circular(22),
            boxShadow: [
              BoxShadow(
                color: scheme.primary.withValues(alpha: 0.18),
                blurRadius: 22,
                offset: const Offset(0, 10),
              ),
            ],
          ),
          child: ClipRRect(
            borderRadius: BorderRadius.circular(22),
            child: Stack(
              children: [
                Positioned(
                  right: -42,
                  top: -62,
                  child: Container(
                    width: 190,
                    height: 190,
                    decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      border: Border.all(color: scheme.onPrimary.withValues(alpha: 0.09), width: 28),
                    ),
                  ),
                ),
                Positioned(
                  right: 42,
                  bottom: -105,
                  child: Container(
                    width: 150,
                    height: 150,
                    decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      color: scheme.onPrimary.withValues(alpha: 0.045),
                    ),
                  ),
                ),
                Padding(
                  padding: const EdgeInsets.fromLTRB(22, 21, 22, 20),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          Container(
                            width: 30,
                            height: 30,
                            decoration: BoxDecoration(
                              color: scheme.onPrimary.withValues(alpha: 0.13),
                              borderRadius: BorderRadius.circular(9),
                            ),
                            child: Icon(Icons.account_balance_wallet_outlined, size: 16, color: scheme.onPrimary),
                          ),
                          const SizedBox(width: 10),
                          Expanded(
                            child: Text(
                              'TOTAL SPENT · $monthName'.toUpperCase(),
                              style: theme.textTheme.labelMedium?.copyWith(
                                color: scheme.onPrimary.withValues(alpha: 0.78),
                                letterSpacing: 1.0,
                              ),
                            ),
                          ),
                          Icon(Icons.north_east_rounded, size: 18, color: scheme.onPrimary.withValues(alpha: 0.75)),
                        ],
                      ),
                      const SizedBox(height: 17),
                      FittedBox(
                        fit: BoxFit.scaleDown,
                        alignment: Alignment.centerLeft,
                        child: Text(
                          currencyFormat.format(totalSpent),
                          style: theme.textTheme.displayMedium?.copyWith(
                            color: scheme.onPrimary,
                            fontWeight: FontWeight.w600,
                            letterSpacing: -1.8,
                          ),
                        ),
                      ),
                      const SizedBox(height: 18),
                      Row(
                        children: [
                          Icon(Icons.receipt_long_outlined, size: 15, color: scheme.onPrimary.withValues(alpha: 0.75)),
                          const SizedBox(width: 7),
                          Text(
                            '${transactions.length} transactions recorded',
                            style: theme.textTheme.bodySmall?.copyWith(
                              color: scheme.onPrimary.withValues(alpha: 0.78),
                              fontWeight: FontWeight.w500,
                            ),
                          ),
                          const Spacer(),
                          Container(
                            padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 5),
                            decoration: BoxDecoration(
                              color: scheme.onPrimary.withValues(alpha: 0.13),
                              borderRadius: BorderRadius.circular(8),
                            ),
                            child: Text('THIS MONTH', style: theme.textTheme.labelSmall?.copyWith(color: scheme.onPrimary, letterSpacing: 0.7)),
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        );
      },
      loading: () => Container(
        height: 178,
        width: double.infinity,
        decoration: BoxDecoration(color: theme.colorScheme.surfaceContainerHigh, borderRadius: BorderRadius.circular(22)),
      ),
      error: (e, s) => const SizedBox(height: 150, child: Center(child: Icon(Icons.error_outline))),
    );
  }
}
