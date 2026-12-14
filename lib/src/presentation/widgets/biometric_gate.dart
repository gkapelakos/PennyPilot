import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../providers/privacy_provider.dart';

class BiometricGate extends ConsumerStatefulWidget {
  final Widget child;
  const BiometricGate({super.key, required this.child});

  @override
  ConsumerState<BiometricGate> createState() => _BiometricGateState();
}

class _BiometricGateState extends ConsumerState<BiometricGate>
    with WidgetsBindingObserver {
  bool locked = false;
  bool checking = false;
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    locked = ref.read(isBiometricEnabledProvider);
    if (locked) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) unlock();
      });
    }
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (checking) return;
    if (state == AppLifecycleState.paused &&
        ref.read(isBiometricEnabledProvider)) {
      setState(() => locked = true);
    }
    if (state == AppLifecycleState.resumed && locked) unlock();
  }

  Future<void> unlock() async {
    if (checking) return;
    setState(() => checking = true);
    final success = await ref.read(privacyServiceProvider).authenticate();
    if (mounted) {
      setState(() {
        locked = !success;
        checking = false;
      });
    }
  }

  @override
  Widget build(BuildContext context) => Stack(fit: StackFit.expand, children: [
        // Keep navigation and unfinished forms intact across a screen lock.
        Visibility(
            visible: !locked,
            maintainState: true,
            child: ExcludeFocus(excluding: locked, child: widget.child)),
        if (locked)
          Material(
              child: Center(
                  child: Column(mainAxisSize: MainAxisSize.min, children: [
            const Icon(Icons.lock_outline, size: 48),
            const SizedBox(height: 18),
            Text('PennyPilot',
                style: Theme.of(context).textTheme.headlineSmall),
            const SizedBox(height: 18),
            if (checking)
              const CircularProgressIndicator()
            else
              FilledButton.icon(
                  icon: const Icon(Icons.fingerprint),
                  onPressed: unlock,
                  label: const Text('Unlock')),
          ]))),
      ]);
}
