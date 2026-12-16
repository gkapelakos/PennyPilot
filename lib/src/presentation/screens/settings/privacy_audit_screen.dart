import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../../localization/generated/app_localizations.dart';
import '../../../services/auth_service.dart';
import '../../providers/privacy_provider.dart';

class PrivacyAuditScreen extends ConsumerWidget {
  const PrivacyAuditScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final local = ref.watch(isLocalOnlyModeProvider);
    final lock = ref.watch(isBiometricEnabledProvider);
    final accounts = ref.watch(authServiceProvider);
    final l = AppLocalizations.of(context)!;
    return Scaffold(
        appBar: AppBar(title: Text(l.privacyAudit)),
        body: ListView(padding: const EdgeInsets.all(14), children: [
          ListTile(
              leading: Icon(local ? Icons.cloud_off : Icons.cloud_outlined),
              title: Text(l.localOnlyMode),
              subtitle: Text(local
                  ? 'On. Mail, exchange rates and update checks are paused.'
                  : 'Off. The app can check GitHub for updates, request exchange rates and scan connected inboxes when you ask.')),
          ListTile(
              leading: Icon(lock ? Icons.lock_outline : Icons.lock_open),
              title: Text(l.biometricLock),
              subtitle: Text(lock
                  ? 'Device authentication is required on open and after leaving the app.'
                  : 'Off. Anyone with access to this unlocked device can open the app.')),
          ListTile(
              leading: const Icon(Icons.mail_outline),
              title: Text(l.accounts),
              subtitle: Text(accounts.when(
                  loading: () => 'Checking saved connections…',
                  error: (_, __) => 'Could not load accounts.',
                  data: (list) => list.isEmpty
                      ? l.noAccountsConnected
                      : list.map((a) => a.provider.label).join(', ')))),
          const Divider(),
          const ListTile(
              title: Text('Mail access'),
              subtitle: Text(
                  'Google and Microsoft sign-in request read permissions. App-specific passwords for Gmail and iCloud can grant broader access. PennyPilot opens the inbox in read-only mode. Saved account details and credentials use secure storage.')),
          const ListTile(
              title: Text('Receipts and exports'),
              subtitle: Text(
                  'Receipt processing runs on your device. On Android the ledger uses SQLCipher. Wi-Fi sync is manual and uses a one-time pairing code. CSV exports are unencrypted and can be read by anyone you share them with.')),
        ]));
  }
}
