import 'dart:async';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../data/models/subscription_model.dart';
import '../providers/data_providers.dart' show subscriptionsProvider;
import '../providers/theme_provider.dart';
import '../providers/app_state_provider.dart';

const _key = 'renewalAlerts';
const _home = MethodChannel('pennypilot/home');
final renewalEnabledProvider = StateProvider<bool>(
    (ref) => ref.watch(sharedPreferencesProvider).getBool(_key) ?? false);

List<String> reminderDates(Iterable<SubscriptionModel> items, DateTime now) {
  final dates = <String>{};
  for (final item in items) {
    if (item.lifecycleState != SubscriptionLifecycleState.active &&
        item.lifecycleState != SubscriptionLifecycleState.trial) {
      continue;
    }
    final date = item.nextRenewalDate.toLocal();
    final notify = DateTime(date.year, date.month, date.day - 1, 9);
    if (notify.isAfter(now)) {
      dates.add(notify.millisecondsSinceEpoch.toString());
    }
  }
  return dates.toList()..sort();
}

final renewalScheduler = Provider<void>((ref) {
  if (kIsWeb || defaultTargetPlatform != TargetPlatform.android) return;
  final enabled = ref.watch(renewalEnabledProvider) &&
      ref.watch(appStateProvider).hasCompletedOnboarding;
  final items = enabled
      ? ref.watch(subscriptionsProvider).asData?.value
      : <SubscriptionModel>[];
  if (items == null) return;
  final dates = reminderDates(items, DateTime.now());
  unawaited(
      _home.invokeMethod<void>('renewals', dates).catchError((Object error) {
    debugPrint('Renewal scheduling failed (${error.runtimeType})');
  }));
});

class RenewalSettings extends ConsumerWidget {
  const RenewalSettings({super.key});
  @override
  Widget build(BuildContext context, WidgetRef ref) {
    if (kIsWeb || defaultTargetPlatform != TargetPlatform.android) {
      return const SizedBox.shrink();
    }
    return SwitchListTile(
        secondary: const Icon(Icons.notifications_outlined),
        title: const Text('Renewal reminders'),
        subtitle: const Text(
            'One private reminder around 09:00 the day before a renewal. No names or amounts.'),
        value: ref.watch(renewalEnabledProvider),
        onChanged: (value) async {
          if (value && await _home.invokeMethod<bool>('permission') != true) {
            if (context.mounted) {
              ScaffoldMessenger.of(context).showSnackBar(const SnackBar(
                  content: Text(
                      'Allow notifications in Android settings to enable reminders.')));
            }
            return;
          }
          if (!context.mounted) return;
          final prefs = ref.read(sharedPreferencesProvider);
          if (await prefs.setBool(_key, value) && context.mounted) {
            ref.read(renewalEnabledProvider.notifier).state = value;
          }
        });
  }
}
