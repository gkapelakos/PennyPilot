import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';
import 'package:url_launcher/url_launcher.dart';
import '../../../localization/generated/app_localizations.dart';
import '../../../services/auth_service.dart';
import '../../../services/mail_sources.dart';
import '../../providers/privacy_provider.dart';
import '../../widgets/status_dialogs.dart';

class ConnectEmailScreen extends ConsumerStatefulWidget {
  const ConnectEmailScreen({super.key});
  @override
  ConsumerState<ConnectEmailScreen> createState() => _ConnectState();
}

class _ConnectState extends ConsumerState<ConnectEmailScreen> {
  MailProvider? busy;
  Future<void> change(MailProvider provider, MailAccount? account,
      {bool appPassword = false}) async {
    if (busy != null) return;
    final auth = ref.read(authServiceProvider.notifier);

    try {
      if (account != null) {
        final confirmed = await showDialog<bool>(
            context: context,
            builder: (ctx) => AlertDialog(
                    title: Text('Disconnect ${provider.label}?'),
                    content: const Text(
                        'Remove access on this device. Previously imported transactions will stay in your ledger.'),
                    actions: [
                      TextButton(
                          onPressed: () => Navigator.pop(ctx),
                          child: Text(
                              MaterialLocalizations.of(ctx).cancelButtonLabel)),
                      FilledButton(
                          onPressed: () => Navigator.pop(ctx, true),
                          child: const Text('Disconnect'))
                    ]));
        if (confirmed == true && mounted) {
          setState(() => busy = provider);
          await auth.disconnect(provider);
        }
        return;
      }
      var clientId = outlookClientId;
      if (provider == MailProvider.outlook && clientId.isEmpty) {
        if (!mounted) return;
        var id = '';
        final value = await showDialog<String>(
            context: context,
            builder: (ctx) => AlertDialog(
                    scrollable: true,
                    title: const Text('Connect Outlook'),
                    content: Column(mainAxisSize: MainAxisSize.min, children: [
                      const Text(
                          'Use your own Microsoft Entra public application with Mail.Read and User.Read delegated permissions. Register this mobile redirect URI:'),
                      const SelectableText(
                          'com.example.pennypilot:/oauthredirect'),
                      TextField(
                          onChanged: (value) => id = value.trim(),
                          decoration: const InputDecoration(
                              labelText: 'Application (client) ID')),
                    ]),
                    actions: [
                      TextButton(
                          onPressed: () => Navigator.pop(ctx),
                          child: const Text('Cancel')),
                      FilledButton(
                          onPressed: () => Navigator.pop(ctx, id),
                          child: const Text('Sign in'))
                    ]));
        if (value == null) return;
        clientId = value;
      }
      var credentials = ('', '');
      if (provider == MailProvider.icloud || appPassword) {
        if (!mounted) return;
        final values = await showDialog<(String, String)>(
            context: context, builder: (_) => _AppPassword(provider));
        if (values == null) return;
        credentials = values;
      }
      if (!mounted) return;
      setState(() => busy = provider);
      final connected = await auth.connect(provider,
          email: credentials.$1, password: credentials.$2, clientId: clientId);
      if (connected && mounted) {
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(
            content: Text(
                AppLocalizations.of(context)!.connectedTo(provider.label))));
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context)
            .showSnackBar(SnackBar(content: Text(mailError(e))));
      }
    } finally {
      if (mounted) setState(() => busy = null);
    }
  }

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context)!;
    final local = ref.watch(isLocalOnlyModeProvider);
    final theme = Theme.of(context);
    return Scaffold(
        appBar: AppBar(title: Text(l.accounts)),
        body: ref.watch(authServiceProvider).when(
            loading: () => const Center(child: CircularProgressIndicator()),
            error: (_, __) => Center(
                child: FilledButton(
                    onPressed: () => ref.invalidate(authServiceProvider),
                    child: Text(l.tryAgain))),
            data: (accounts) => ListView(
                    padding: const EdgeInsets.fromLTRB(18, 10, 18, 40),
                    children: [
                      Text(
                          local
                              ? 'Email is paused. Turn off local-only mode in Privacy to connect or scan.'
                              : 'Scan up to 100 matching emails per inbox. Processing stays on this device.',
                          style: theme.textTheme.bodyLarge),
                      const SizedBox(height: 18),
                      for (final provider in MailProvider.values)
                        Builder(builder: (context) {
                          final account = accounts
                              .where((a) => a.provider == provider)
                              .firstOrNull;
                          final configured = provider != MailProvider.outlook ||
                              outlookClientId.isNotEmpty;
                          final sync = account?.lastSync;
                          return Card(
                              child: Column(children: [
                            ListTile(
                                contentPadding: const EdgeInsets.symmetric(
                                    horizontal: 16, vertical: 6),
                                leading: Icon(
                                    switch (provider) {
                                      MailProvider.gmail => Icons.mail_outline,
                                      MailProvider.outlook =>
                                        Icons.inbox_outlined,
                                      MailProvider.icloud =>
                                        Icons.cloud_outlined
                                    },
                                    color: theme.colorScheme.primary),
                                title: Text(account == null && configured
                                    ? switch (provider) {
                                        MailProvider.gmail => l.connectGmail,
                                        MailProvider.outlook =>
                                          l.connectOutlook,
                                        MailProvider.icloud => l.connectICloud
                                      }
                                    : provider.label),
                                subtitle: account != null
                                    ? Text(
                                        '${account.address}\n${sync == null ? 'Not scanned yet' : 'Last scan · ${DateFormat.yMMMd(l.localeName).add_jm().format(sync)}'}')
                                    : !configured
                                        ? const Text(
                                            'Tap to use your Microsoft app registration.')
                                        : null,
                                trailing: busy == provider
                                    ? const SizedBox.square(
                                        dimension: 22,
                                        child: CircularProgressIndicator(
                                            strokeWidth: 2))
                                    : account == null
                                        ? const Icon(Icons.add_rounded)
                                        : IconButton(
                                            tooltip: 'Disconnect',
                                            onPressed: busy == null
                                                ? () =>
                                                    change(provider, account)
                                                : null,
                                            icon: const Icon(Icons.link_off)),
                                onTap: busy == null && account == null && !local
                                    ? () => change(provider, null)
                                    : null),
                            if (!local && provider == MailProvider.gmail)
                              Wrap(alignment: WrapAlignment.center, children: [
                                if (account != null)
                                  TextButton(
                                      onPressed: busy == null
                                          ? () => change(provider, null)
                                          : null,
                                      child:
                                          const Text('Reconnect with Google')),
                                TextButton(
                                    onPressed: busy == null
                                        ? () => change(provider, null,
                                            appPassword: true)
                                        : null,
                                    child: const Text(
                                        'Use a Google app password')),
                              ]),
                            if (account != null && configured && !local)
                              Padding(
                                  padding:
                                      const EdgeInsets.fromLTRB(16, 0, 16, 12),
                                  child: SizedBox(
                                      width: double.infinity,
                                      child: FilledButton.tonalIcon(
                                          icon: const Icon(Icons.sync),
                                          label: Text(l.scanEmails),
                                          onPressed: busy == null
                                              ? () => runMailScan(context, ref,
                                                  account: account)
                                              : null))),
                          ]));
                        }),
                      if (accounts.isNotEmpty && !local)
                        TextButton.icon(
                            onPressed: busy == null
                                ? () => runMailScan(context, ref, preview: true)
                                : null,
                            icon: const Icon(Icons.preview_outlined),
                            label: const Text('Preview up to 5 receipts')),
                    ])));
  }
}

class _AppPassword extends StatefulWidget {
  final MailProvider provider;
  const _AppPassword(this.provider);
  @override
  State<_AppPassword> createState() => _PasswordState();
}

class _PasswordState extends State<_AppPassword> {
  final address = TextEditingController();
  final password = TextEditingController();
  @override
  void dispose() {
    address.dispose();
    password.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final gmail = widget.provider == MailProvider.gmail;
    return AlertDialog(
        scrollable: true,
        title: Text(gmail ? 'Gmail app password' : 'iCloud Mail'),
        content: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(gmail
                  ? 'For personal Gmail accounts with 2-Step Verification. Create a password for PennyPilot in Google App Passwords. Some accounts do not offer this option.'
                  : 'Create an app-specific password in Apple Account under Sign-In and Security.'),
              const SizedBox(height: 8),
              const Text(
                  'Use only an app password. It can grant broad mail access. PennyPilot stores it securely on this device and opens the inbox read-only.'),
              TextButton(
                  onPressed: () => launchUrl(
                      gmail
                          ? Uri.https('myaccount.google.com', '/apppasswords')
                          : Uri.https('account.apple.com', '/'),
                      mode: LaunchMode.externalApplication),
                  child: Text(gmail
                      ? 'Open Google App Passwords'
                      : 'Open Apple Account')),
              TextField(
                  controller: address,
                  keyboardType: TextInputType.emailAddress,
                  autocorrect: false,
                  decoration: InputDecoration(
                      labelText:
                          gmail ? 'Gmail address' : 'iCloud Mail address')),
              const SizedBox(height: 16),
              TextField(
                  controller: password,
                  obscureText: true,
                  autocorrect: false,
                  enableSuggestions: false,
                  decoration: InputDecoration(
                      labelText: 'App-specific password',
                      hintText: gmail
                          ? 'xxxx xxxx xxxx xxxx'
                          : 'xxxx-xxxx-xxxx-xxxx')),
            ]),
        actions: [
          TextButton(
              onPressed: () => Navigator.pop(context),
              child: Text(MaterialLocalizations.of(context).cancelButtonLabel)),
          FilledButton(
              onPressed: () => Navigator.pop(context,
                  (address.text.trim().toLowerCase(), password.text.trim())),
              child: const Text('Connect'))
        ]);
  }
}
