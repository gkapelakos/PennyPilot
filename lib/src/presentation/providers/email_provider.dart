import 'app_state_provider.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:pennypilot/src/services/email_service.dart';
import 'package:pennypilot/src/services/auth_service.dart';
import 'package:pennypilot/src/presentation/providers/data_providers.dart';
import 'package:pennypilot/src/presentation/providers/privacy_provider.dart';

final emailServiceProvider = Provider<EmailService>((ref) {
  final authService = ref.watch(authServiceProvider.notifier);
  final receiptService = ref.watch(receiptExtractionServiceProvider);
  final subscriptionService =
      ref.watch(subscriptionIntelligenceServiceProvider);
  final categorizationService = ref.watch(categorizationServiceProvider);
  final privacyService = ref.watch(privacyServiceProvider);
  final isar = ref.watch(isarProvider);

  return EmailService(authService, receiptService, subscriptionService,
      categorizationService, privacyService, isar,
      currency: ref.watch(appStateProvider.select((s) => s.currencyCode)));
});
