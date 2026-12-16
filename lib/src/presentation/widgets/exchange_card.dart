import 'dart:async';
import '../../services/nearby_ledger.dart';
import '../providers/privacy_provider.dart';
import '../../data/models/transaction_model.dart';
import 'dart:io';
import 'dart:isolate';
import 'dart:typed_data';
import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../services/ledger_exchange.dart';
import '../providers/database_provider.dart';
import '../providers/ledger_provider.dart';

class ExchangeCard extends ConsumerStatefulWidget {
  const ExchangeCard({super.key});
  @override
  ConsumerState<ExchangeCard> createState() => _ExchangeState();
}

// Keep isolate closures away from the widget tree and native database handles.
Future<Uint8List> _seal(String password, List<Map<String, dynamic>> rows) =>
    Isolate.run(() => LedgerExchange.seal(password, rows));
Future<List<TransactionModel>> _open(String password, Uint8List bytes) =>
    Isolate.run(() => LedgerExchange.open(password, bytes));

class _ExchangeState extends ConsumerState<ExchangeCard> {
  NearbyLedger? active;
  @override
  void dispose() {
    active?.close();
    super.dispose();
  }

  Future<void> nearby(bool host) async {
    if (busy) return;
    final channel = NearbyLedger();
    active = channel;
    setState(() => busy = true);
    DialogRoute<void>? dialog;
    try {
      String code = NearbyLedger.newCode();
      InternetAddress? address;
      int? port;
      if (host) {
        final ip = await NearbyLedger.interface();
        final assigned = await channel.listen(ip);
        if (!mounted) return;
        final route = DialogRoute<void>(
            context: context,
            barrierDismissible: false,
            builder: (ctx) => AlertDialog(
                    title: const Text('Waiting for your other phone'),
                    content: Column(
                        mainAxisSize: MainAxisSize.min,
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          const Text(
                              'On the same Wi-Fi, tap Join and enter this one-time code within two minutes. Both ledgers will exchange new purchases. Keep this code private.'),
                          const SizedBox(height: 12),
                          SelectableText('${ip.address}:$assigned/$code',
                              style: const TextStyle(
                                  fontFamily: 'monospace', fontSize: 18)),
                        ]),
                    actions: [
                      TextButton(
                          onPressed: () => Navigator.pop(ctx),
                          child: const Text('Cancel'))
                    ]));
        dialog = route;
        unawaited(Navigator.of(context, rootNavigator: true)
            .push(route)
            .whenComplete(channel.close));
      } else {
        String input = '';
        final data = await showDialog<String>(
            context: context,
            builder: (ctx) => AlertDialog(
                    scrollable: true,
                    title: const Text('Join your other phone'),
                    content: Column(mainAxisSize: MainAxisSize.min, children: [
                      const Text(
                          'Use the code from your own phone on this Wi-Fi. Both devices will send their ledger and merge new transactions.'),
                      TextField(
                          autocorrect: false,
                          enableSuggestions: false,
                          onChanged: (s) => input = s.trim(),
                          decoration: const InputDecoration(
                              labelText: 'One-time code')),
                    ]),
                    actions: [
                      TextButton(
                          onPressed: () => Navigator.pop(ctx),
                          child: const Text('Cancel')),
                      FilledButton(
                          onPressed: () => Navigator.pop(ctx, input),
                          child: const Text('Sync'))
                    ]));
        if (data == null || !mounted) return;
        final parts = data.split(RegExp('[:/]'));
        if (parts.length != 3) throw const FormatException();
        address = InternetAddress(parts.first);
        if (!NearbyLedger.privateAddress(address)) {
          throw const FormatException();
        }
        port = int.parse(parts[1]);
        code = parts.last;
      }
      final local = ref
          .read(ledgerProvider)
          .requireValue
          .map(LedgerExchange.row)
          .toList();
      final rows =
          await channel.exchange(code, local, address: address, port: port);
      if (!mounted || ref.read(isLocalOnlyModeProvider)) return;
      final added = await LedgerExchange.merge(
          ref.read(isarProvider), ref.read(ledgerProvider).requireValue, rows);
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(
            content: Text('Synced · $added new transactions on this device.')));
      }
    } catch (_) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(const SnackBar(
            content: Text(
                'Sync stopped. Check the Wi-Fi and generate a fresh code.')));
      }
    } finally {
      channel.close();
      if (dialog != null && dialog.isActive) {
        dialog.navigator?.removeRoute(dialog);
      }
      active = null;
      if (mounted) setState(() => busy = false);
    }
  }

  bool busy = false;
  Future<void> transfer(bool send) async {
    if (busy) return;
    String secret = '', confirm = '';
    final password = await showDialog<String>(
        context: context,
        builder: (ctx) => StatefulBuilder(
            builder: (ctx, update) => AlertDialog(
                    scrollable: true,
                    title: Text(send ? 'Encrypt ledger' : 'Unlock ledger'),
                    content: Column(mainAxisSize: MainAxisSize.min, children: [
                      TextField(
                          obscureText: true,
                          autocorrect: false,
                          enableSuggestions: false,
                          onChanged: (s) => update(() => secret = s),
                          decoration: const InputDecoration(
                              labelText: 'Passphrase',
                              helperText: 'At least 12 characters')),
                      if (send)
                        TextField(
                            obscureText: true,
                            autocorrect: false,
                            enableSuggestions: false,
                            onChanged: (s) => update(() => confirm = s),
                            decoration: const InputDecoration(
                                labelText: 'Repeat passphrase')),
                    ]),
                    actions: [
                      TextButton(
                          onPressed: () => Navigator.pop(ctx),
                          child: const Text('Cancel')),
                      FilledButton(
                          onPressed: secret.trim().length >= 12 &&
                                  (!send || confirm == secret)
                              ? () => Navigator.pop(ctx, secret)
                              : null,
                          child: const Text('Continue'))
                    ])));
    if (password == null || !mounted) return;
    setState(() => busy = true);
    try {
      if (send) {
        final rows = ref
            .read(ledgerProvider)
            .requireValue
            .map(LedgerExchange.row)
            .toList();
        final bytes = await _seal(password, rows);
        if (!mounted) return;
        await FilePicker.platform
            .saveFile(fileName: 'PennyPilot.ppl', bytes: bytes);
      } else {
        final result = await FilePicker.platform.pickFiles();
        if (result == null || !mounted) return;
        final file = result.files.single;
        if (file.size > LedgerExchange.maxSize || file.path == null) {
          throw const FormatException();
        }
        final rows =
            await _open(password, await File(file.path!).readAsBytes());
        if (!mounted) return;
        final count = LedgerExchange.additions(
                ref.read(ledgerProvider).requireValue, rows)
            .length;
        final approved = await showDialog<bool>(
            context: context,
            builder: (ctx) => AlertDialog(
                    title: Text('$count new transactions'),
                    content: const Text(
                        'Matching purchases are skipped. Changed entries may appear as separate purchases. No existing records will be removed.'),
                    actions: [
                      TextButton(
                          onPressed: () => Navigator.pop(ctx),
                          child: const Text('Close')),
                      if (count > 0)
                        FilledButton(
                            onPressed: () => Navigator.pop(ctx, true),
                            child: const Text('Merge'))
                    ]));
        if (approved != true || !mounted) return;
        final added = await LedgerExchange.merge(ref.read(isarProvider),
            ref.read(ledgerProvider).requireValue, rows);
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
              SnackBar(content: Text('Added $added transactions.')));
        }
      }
    } catch (_) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(const SnackBar(
            content: Text(
                'Could not transfer the ledger. Check the file, size and passphrase.')));
      }
    } finally {
      if (mounted) setState(() => busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final ready = ref.watch(ledgerProvider).asData != null && !busy;
    return Card(
        child: Padding(
            padding: const EdgeInsets.all(16),
            child:
                Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text('Sync between devices',
                  style: Theme.of(context).textTheme.titleMedium),
              const SizedBox(height: 8),
              const Text(
                  'Use the same Wi-Fi for two-way sync or move an encrypted file manually. Only new transactions are merged. Edits, deletions, splits, subscriptions and settings stay local.'),
              const SizedBox(height: 12),
              if (!ref.watch(isLocalOnlyModeProvider))
                Wrap(spacing: 8, children: [
                  FilledButton(
                      onPressed: ready ? () => nearby(true) : null,
                      child: const Text('Host on Wi-Fi')),
                  FilledButton.tonal(
                      onPressed: ready ? () => nearby(false) : null,
                      child: const Text('Join')),
                ])
              else
                const Text('Wi-Fi sync is off in local-only mode.'),
              if (busy) const LinearProgressIndicator(),
              Wrap(spacing: 8, children: [
                FilledButton.tonal(
                    onPressed: ready ? () => transfer(true) : null,
                    child: const Text('Save file')),
                OutlinedButton(
                    onPressed: ready ? () => transfer(false) : null,
                    child: const Text('Merge file')),
              ]),
            ])));
  }
}
