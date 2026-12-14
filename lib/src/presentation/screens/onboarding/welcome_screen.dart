import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:package_info_plus/package_info_plus.dart';
import '../../../localization/generated/app_localizations.dart';
import '../../providers/app_state_provider.dart';
import '../../widgets/pilot_art.dart';

class WelcomeScreen extends ConsumerStatefulWidget {
  const WelcomeScreen({super.key});

  @override
  ConsumerState<WelcomeScreen> createState() => _WelcomeScreenState();
}

class _WelcomeScreenState extends ConsumerState<WelcomeScreen> {
  final package = PackageInfo.fromPlatform();
  bool busy = false;

  Future<void> start() async {
    setState(() => busy = true);
    final settings = ref.read(appStateProvider.notifier);
    try {
      await settings.completeOnboarding();
      if (mounted) context.go('/dashboard');
    } finally {
      if (mounted) setState(() => busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final l = AppLocalizations.of(context)!;
    final state = ref.watch(appStateProvider);
    final settings = ref.read(appStateProvider.notifier);
    const languages = {
      'en': 'English',
      'de': 'Deutsch',
      'fr': 'Français',
      'el': 'Ελληνικά'
    };
    return Scaffold(
        body: SafeArea(
            child: Center(
                child: SingleChildScrollView(
      padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 20),
      child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 430),
          child:
              Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            Row(children: [
              const Expanded(child: PilotWordmark()),
              FutureBuilder<PackageInfo>(
                  future: package,
                  builder: (_, snap) => Text(snap.data?.version ?? '',
                      style: theme.textTheme.labelSmall?.copyWith(
                          color: theme.colorScheme.onSurfaceVariant))),
            ]),
            const SizedBox(height: 32),
            ClipRRect(
                borderRadius: BorderRadius.circular(24),
                child: const AspectRatio(
                    aspectRatio: 1.7,
                    child: CustomPaint(painter: FlightPath()))),
            const SizedBox(height: 28),
            Text(l.welcomeHeading,
                style: theme.textTheme.displaySmall?.copyWith(
                    fontWeight: FontWeight.w700,
                    letterSpacing: -1.65,
                    height: 1.04)),
            const SizedBox(height: 14),
            Text(l.welcomeBody,
                style: theme.textTheme.bodyLarge?.copyWith(
                    color: theme.colorScheme.onSurfaceVariant, height: 1.4)),
            const SizedBox(height: 26),
            DropdownButtonFormField<String>(
              isExpanded: true,
              initialValue: state.languageCode ?? l.localeName,
              decoration: InputDecoration(
                  labelText: l.language,
                  prefixIcon: const Icon(Icons.language_rounded)),
              items: [
                for (final name in languages.entries)
                  DropdownMenuItem(value: name.key, child: Text(name.value))
              ],
              onChanged: busy ? null : settings.setLanguage,
            ),
            const SizedBox(height: 12),
            DropdownButtonFormField<String>(
              isExpanded: true,
              initialValue: state.currencyCode,
              menuMaxHeight: 340,
              decoration: InputDecoration(
                  labelText: l.primaryCurrency,
                  prefixIcon: const Icon(Icons.toll_outlined)),
              items: [
                for (final c in popularCurrencies)
                  DropdownMenuItem(
                      value: c.code,
                      child: Text('${c.code}   ${c.symbol}',
                          overflow: TextOverflow.ellipsis))
              ],
              onChanged: busy
                  ? null
                  : (code) {
                      if (code != null) settings.setCurrency(code);
                    },
            ),
            const SizedBox(height: 24),
            FilledButton(
                onPressed: busy ? null : start,
                child: Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Flexible(
                          child: Text(l.getStarted,
                              style: const TextStyle(
                                  fontWeight: FontWeight.w700, fontSize: 17))),
                      const Icon(Icons.arrow_forward_rounded)
                    ])),
          ])),
    ))));
  }
}
