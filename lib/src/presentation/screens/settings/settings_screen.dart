import '../../widgets/renewal_settings.dart';
import '../../providers/privacy_provider.dart';
import 'package:package_info_plus/package_info_plus.dart';
import '../../widgets/choice_field.dart';
import 'package:flutter/material.dart';
import 'package:pennypilot/src/presentation/screens/settings/manage_categories_screen.dart';
import 'package:pennypilot/src/presentation/screens/settings/privacy_security_screen.dart';
import 'package:pennypilot/src/presentation/screens/settings/backup_screen.dart';
import 'package:pennypilot/src/presentation/screens/converter/converter_screen.dart';
import 'package:pennypilot/src/presentation/screens/settings/privacy_audit_screen.dart';
import 'package:pennypilot/src/presentation/screens/settings/email_scanner_controls_screen.dart';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:pennypilot/src/presentation/providers/theme_provider.dart';
import 'package:pennypilot/src/presentation/widgets/status_dialogs.dart';
import 'package:pennypilot/src/services/auth_service.dart';

import 'package:pennypilot/src/presentation/screens/auth/connect_email_screen.dart';
import 'package:pennypilot/src/presentation/providers/app_state_provider.dart';
import 'package:url_launcher/url_launcher.dart';
import 'package:pennypilot/src/services/update_service.dart';
import 'package:pennypilot/src/localization/generated/app_localizations.dart';

class SettingsScreen extends ConsumerStatefulWidget {
  const SettingsScreen({super.key});

  @override
  ConsumerState<SettingsScreen> createState() => _SettingsScreenState();
}

class _SettingsScreenState extends ConsumerState<SettingsScreen> {
  final UpdateService _updateService = UpdateService();
  UpdateInfo? _updateInfo;
  String _appVersion = '...';
  bool _checkingForUpdates = true;

  @override
  void initState() {
    super.initState();
    _checkForUpdates();
  }

  Future<void> _checkForUpdates() async {
    try {
      if (ref.read(isLocalOnlyModeProvider)) {
        final version = (await PackageInfo.fromPlatform()).version;
        if (mounted) {
          setState(() {
            _appVersion = version;
            _checkingForUpdates = false;
          });
        }
        return;
      }
      final result = await _updateService.checkForUpdates();
      if (!mounted) return;
      setState(() {
        _updateInfo = result;
        _appVersion = result.currentVersion;
        _checkingForUpdates = false;
      });
    } catch (_) {
      if (!mounted) return;
      setState(() => _checkingForUpdates = false);
    }
  }

  Future<void> _showVersionDetails() async {
    if (_checkingForUpdates) return;
    if (ref.read(isLocalOnlyModeProvider)) {
      ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(AppLocalizations.of(context)!.localOnlyMode)));
      return;
    }
    if (_updateInfo == null) {
      await _checkForUpdates();
    }
    if (!mounted) return;

    final update = _updateInfo;
    if (update == null) {
      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(
          content: Text('Could not check for updates. Try again later.')));
      return;
    }
    if (!update.updateAvailable) {
      await showDialog<void>(
        context: context,
        builder: (dialogContext) => AlertDialog(
          title: const Text('PennyPilot is up to date'),
          content: Text('Version $_appVersion is currently installed.'),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(dialogContext),
              child: const Text('Close'),
            ),
          ],
        ),
      );
      return;
    }

    await showDialog<void>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const Text('Update available'),
        content: Text(
          'PennyPilot ${update.latestVersion} is available. '
          'You are running ${update.currentVersion}. '
          'Your financial data stays on this device when the update is '
          'installed over the existing app.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogContext),
            child: const Text('Later'),
          ),
          FilledButton(
            onPressed: () async {
              Navigator.pop(dialogContext);
              await launchUrl(
                Uri.parse(update.releaseUrl),
                mode: LaunchMode.externalApplication,
              );
            },
            child: const Text('View update'),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final connectedEmails =
        ref.watch(authServiceProvider).valueOrNull ?? const [];
    final l10n = AppLocalizations.of(context)!;

    return Scaffold(
      body: CustomScrollView(
        slivers: [
          SliverAppBar.large(title: Text(l10n.settings)),
          SliverToBoxAdapter(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                _settingsSectionHeader(context, l10n.appearance),
                _appearanceSection(context, l10n),
                const RenewalSettings(),
                const SizedBox(height: 24),
                _settingsSectionHeader(context, l10n.accounts),
                _groupWrapper(
                  context,
                  child: Column(
                    children: [
                      ListTile(
                        leading: const Icon(Icons.manage_accounts),
                        title: Text(l10n.manageConnectedAccounts),
                        subtitle: Text(
                          connectedEmails.isEmpty
                              ? l10n.noAccountsConnected
                              : l10n.accountsConnected(connectedEmails.length),
                        ),
                        trailing: const Icon(Icons.chevron_right),
                        onTap: () => Navigator.push(
                          context,
                          MaterialPageRoute(
                            builder: (context) => const ConnectEmailScreen(),
                          ),
                        ),
                      ),
                      ListTile(
                        leading: const Icon(Icons.tune),
                        title: Text(l10n.emailScannerControls),
                        trailing: const Icon(Icons.chevron_right),
                        onTap: () => Navigator.push(
                          context,
                          MaterialPageRoute(
                            builder: (context) =>
                                const EmailScannerControlsScreen(),
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 24),
                _settingsSectionHeader(context, l10n.general),
                _groupWrapper(
                  context,
                  child: Column(
                    children: [
                      ListTile(
                        leading: const Icon(Icons.currency_exchange),
                        title: Text(l10n.primaryCurrency),
                        subtitle: Text(
                          popularCurrencies
                              .firstWhere(
                                (c) =>
                                    c.code ==
                                    ref.watch(appStateProvider).currencyCode,
                                orElse: () => popularCurrencies.first,
                              )
                              .name,
                        ),
                        trailing: const Icon(Icons.chevron_right),
                        onTap: () => _showCurrencyPicker(context, ref),
                      ),
                      ListTile(
                        leading: const Icon(Icons.language),
                        title: Text(l10n.language),
                        subtitle: Text(
                          _getLanguageName(
                            ref.watch(appStateProvider).languageCode,
                          ),
                        ),
                        trailing: const Icon(Icons.chevron_right),
                        onTap: () => _showLanguagePicker(context, ref),
                      ),
                      ListTile(
                        leading: const Icon(Icons.category),
                        title: Text(l10n.manageCategories),
                        trailing: const Icon(Icons.chevron_right),
                        onTap: () => Navigator.push(
                          context,
                          MaterialPageRoute(
                            builder: (context) =>
                                const ManageCategoriesScreen(),
                          ),
                        ),
                      ),
                      ListTile(
                        leading: const Icon(Icons.calculate),
                        title: Text(l10n.currencyConverter),
                        trailing: const Icon(Icons.chevron_right),
                        onTap: () => Navigator.push(
                          context,
                          MaterialPageRoute(
                            builder: (context) =>
                                const CurrencyConverterScreen(),
                          ),
                        ),
                      ),
                      ListTile(
                        leading: const Icon(Icons.security),
                        title: Text(l10n.privacySecurity),
                        trailing: const Icon(Icons.chevron_right),
                        onTap: () => Navigator.push(
                          context,
                          MaterialPageRoute(
                            builder: (context) => const PrivacySecurityScreen(),
                          ),
                        ),
                      ),
                      ListTile(
                        leading: const Icon(Icons.verified_user),
                        title: Text(l10n.privacyAudit),
                        trailing: const Icon(Icons.chevron_right),
                        onTap: () => Navigator.push(
                          context,
                          MaterialPageRoute(
                            builder: (context) => const PrivacyAuditScreen(),
                          ),
                        ),
                      ),
                      ListTile(
                        leading: const Icon(Icons.refresh),
                        title: Text(l10n.rescanEmails),
                        onTap: () => runMailScan(context, ref),
                      ),
                      ListTile(
                        leading: const Icon(Icons.backup),
                        title: Text(l10n.backups),
                        onTap: () => Navigator.push(
                          context,
                          MaterialPageRoute(
                            builder: (context) => const BackupScreen(),
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 24),
                _settingsSectionHeader(context, 'About'),
                _groupWrapper(
                  context,
                  child: ListTile(
                    leading: const Icon(Icons.info_outline),
                    title: Text(l10n.aboutPennyPilot),
                    subtitle: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Text(_appVersion),
                        if (_updateInfo?.updateAvailable == true) ...[
                          const SizedBox(width: 8),
                          Tooltip(
                            message: 'Update available',
                            child: Container(
                              width: 8,
                              height: 8,
                              decoration: BoxDecoration(
                                color: Theme.of(context).colorScheme.error,
                                shape: BoxShape.circle,
                              ),
                            ),
                          ),
                        ],
                        if (_checkingForUpdates) ...[
                          const SizedBox(width: 8),
                          const SizedBox(
                            width: 12,
                            height: 12,
                            child: CircularProgressIndicator(strokeWidth: 1.5),
                          ),
                        ],
                      ],
                    ),
                    onTap: _showVersionDetails,
                  ),
                ),
                const SizedBox(height: 48),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _settingsSectionHeader(BuildContext context, String title) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(28, 16, 16, 12),
      child: Text(
        title.toUpperCase(),
        style: Theme.of(context).textTheme.labelLarge?.copyWith(
              color: Theme.of(context).colorScheme.primary,
              letterSpacing: 1.2,
              fontWeight: FontWeight.bold,
            ),
      ),
    );
  }

  Widget _groupWrapper(BuildContext context, {required Widget child}) {
    return Container(
      margin: const EdgeInsets.symmetric(horizontal: 16),
      decoration: BoxDecoration(
        color: Theme.of(context).colorScheme.surfaceContainerLow,
        borderRadius: BorderRadius.circular(24),
        border: Border.all(
          color: Theme.of(context).colorScheme.outlineVariant.withAlpha(51),
        ),
      ),
      clipBehavior: Clip.antiAlias,
      child: child,
    );
  }

  Widget _appearanceSection(BuildContext context, AppLocalizations l10n) {
    final themeMode = ref.watch(themeModeProvider);
    return Column(
      children: [
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 16),
          child: SegmentedButton<ThemeMode>(
            showSelectedIcon: false,
            segments: [
              ButtonSegment(
                value: ThemeMode.light,
                label: Text(l10n.light),
                icon: const Icon(Icons.light_mode_outlined),
              ),
              ButtonSegment(
                value: ThemeMode.dark,
                label: Text(l10n.dark),
                icon: const Icon(Icons.dark_mode_outlined),
              ),
              ButtonSegment(
                value: ThemeMode.system,
                label: Text(l10n.system),
                icon: const Icon(Icons.brightness_auto),
              ),
            ],
            selected: {themeMode.mode},
            onSelectionChanged: (Set<ThemeMode> newSelection) {
              ref
                  .read(themeModeProvider.notifier)
                  .setThemeMode(newSelection.first);
            },
          ),
        ),
        const SizedBox(height: 12),
        _groupWrapper(
          context,
          child: SwitchListTile(
            title: Text(l10n.pitchBlackOled),
            subtitle: Text(l10n.oledDescription),
            value: themeMode.isOledMode,
            onChanged: (bool value) =>
                ref.read(themeModeProvider.notifier).setOledMode(value),
            secondary: const Icon(Icons.auto_awesome),
          ),
        ),
      ],
    );
  }

  Future<void> _showCurrencyPicker(BuildContext context, WidgetRef ref) async {
    final code = await showChoices(context,
        label: AppLocalizations.of(context)!.selectCurrency,
        value: ref.read(appStateProvider).currencyCode,
        options: {for (final c in currencyNames.keys) c: c},
        description: currencyDescription);
    if (mounted && code != null) {
      await ref.read(appStateProvider.notifier).setCurrency(code);
    }
  }

  Future<void> _showLanguagePicker(BuildContext context, WidgetRef ref) async {
    final code = await showChoices(context,
        label: AppLocalizations.of(context)!.selectLanguage,
        value: ref.read(appStateProvider).languageCode ??
            AppLocalizations.of(context)!.localeName,
        options: languageNames);
    if (mounted && code != null) {
      await ref.read(appStateProvider.notifier).setLanguage(code);
    }
  }

  String _getLanguageName(String? code) {
    switch (code) {
      case 'de':
        return 'Deutsch';
      case 'fr':
        return 'Français';
      case 'el':
        return 'Ελληνικά';
      default:
        return 'English';
    }
  }
}
