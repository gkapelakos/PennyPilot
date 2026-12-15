import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../localization/generated/app_localizations.dart';
import '../../services/auth_service.dart';
import '../../services/mail_sources.dart';
import '../providers/email_provider.dart';
import '../providers/privacy_provider.dart';
import '../screens/auth/connect_email_screen.dart';
import 'transaction_card.dart';

Future<void> runMailScan(BuildContext context, WidgetRef ref,
    {MailAccount? account, String? sender, bool preview = false}) async {
  final l = AppLocalizations.of(context)!;
  final messenger = ScaffoldMessenger.of(context);
  if (ref.read(isLocalOnlyModeProvider)) {
    messenger.showSnackBar(SnackBar(content: Text(l.localOnlyMode)));
    return;
  }
  try {
    final accounts = await ref.read(authServiceProvider.future);
    if (!context.mounted) return;
    if (accounts.isEmpty) {
      await Navigator.of(context)
          .push(MaterialPageRoute(builder: (_) => const ConnectEmailScreen()));
      return;
    }
    final service = ref.read(emailServiceProvider);
    final nav = Navigator.of(context, rootNavigator: true);
    final loading = DialogRoute<void>(
        context: context,
        barrierDismissible: false,
        builder: (_) => PopScope(
            canPop: false,
            child: AlertDialog(
                title: Text(l.scanningEmails),
                content: const LinearProgressIndicator())));
    nav.push(loading);
    late Widget result;
    try {
      if (preview) {
        final entries = await service.previewScan();
        if (!context.mounted) return;
        result = entries.isEmpty
            ? const Text('No new receipts found.')
            : Column(mainAxisSize: MainAxisSize.min, children: [
                for (final tx in entries)
                  ListTile(
                      contentPadding: EdgeInsets.zero,
                      title: Text(tx.merchantName),
                      subtitle: Text(MaterialLocalizations.of(context)
                          .formatMediumDate(tx.date)),
                      trailing: Text(money(context, tx.amount, tx.currency))),
                const Text('Preview only. No transactions were saved.'),
              ]);
      } else {
        final count =
            await service.scanEmails(account: account, sender: sender);
        result = Text(count == 0
            ? 'No new receipts found.'
            : 'Imported $count ${count == 1 ? 'transaction' : 'transactions'}.');
      }
    } finally {
      if (loading.isActive) nav.removeRoute(loading);
    }
    if (context.mounted) {
      await showDialog<void>(
          context: context,
          builder: (ctx) => AlertDialog(
                  scrollable: true,
                  title: Text(preview ? 'Receipt preview' : l.scanComplete),
                  content: result,
                  actions: [
                    FilledButton(
                        onPressed: () => Navigator.pop(ctx),
                        child:
                            Text(MaterialLocalizations.of(ctx).okButtonLabel))
                  ]));
    }
  } catch (e) {
    if (messenger.mounted) {
      messenger.showSnackBar(SnackBar(content: Text(mailError(e))));
    }
  }
}
