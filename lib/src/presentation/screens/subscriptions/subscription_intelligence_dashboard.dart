import '../../widgets/transaction_card.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../providers/database_provider.dart';
import '../../../data/database/app_database.dart';
import 'package:pennypilot/src/presentation/widgets/shadcn_card.dart';
import '../../widgets/scanner/premium_ocr_scanner.dart';
import 'package:pennypilot/src/localization/generated/app_localizations.dart';

class SubscriptionIntelligenceDashboard extends ConsumerWidget {
  const SubscriptionIntelligenceDashboard({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final db = ref.watch(appDatabaseProvider);
    final l10n = AppLocalizations.of(context)!;
    return Scaffold(
      appBar: AppBar(
        title: Text(
          l10n.intelligence,
          style:
              const TextStyle(fontWeight: FontWeight.bold, letterSpacing: -1),
        ),
      ),
      body: SingleChildScrollView(
        padding: const EdgeInsets.all(16.0),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const PremiumOCRScanner(),
            const SizedBox(height: 24),
            _buildSubscriptionList(db),
          ],
        ),
      ),
    );
  }

  Widget _buildSubscriptionList(AppDatabase db) {
    return StreamBuilder<List<Subscription>>(
      stream: db.watchAllSubscriptions(),
      builder: (context, snapshot) {
        final subs = snapshot.data ?? [];
        final l10n = AppLocalizations.of(context)!;
        final theme = Theme.of(context);
        return Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 8),
              child: Text(
                l10n.activeSubscriptions,
                style: theme.textTheme.titleMedium?.copyWith(
                  fontWeight: FontWeight.bold,
                ),
              ),
            ),
            if (subs.isEmpty)
              ShadcnCard(
                child: Center(
                  child: Padding(
                    padding: const EdgeInsets.all(20.0),
                    child: Text(l10n.noSubscriptionsDetected),
                  ),
                ),
              )
            else
              ...subs.map((sub) => Padding(
                    padding: const EdgeInsets.only(bottom: 8.0),
                    child: ShadcnCard(
                      padding: const EdgeInsets.all(12),
                      child: ListTile(
                        contentPadding: EdgeInsets.zero,
                        leading: CircleAvatar(
                          backgroundColor:
                              theme.colorScheme.surfaceContainerHighest,
                          child: Text(sub.serviceName.isNotEmpty
                              ? sub.serviceName.substring(0, 1).toUpperCase()
                              : "?"),
                        ),
                        title: Text(
                          sub.serviceName,
                          style: theme.textTheme.titleSmall
                              ?.copyWith(fontWeight: FontWeight.w600),
                        ),
                        subtitle: Text(
                            "${l10n.nextRenewal}: ${sub.nextRenewalDate.day}/${sub.nextRenewalDate.month}"),
                        trailing: Text(
                          money(context, sub.amount, sub.currency),
                          style: theme.textTheme.titleSmall
                              ?.copyWith(fontWeight: FontWeight.bold),
                        ),
                      ),
                    ),
                  )),
          ],
        );
      },
    );
  }
}
