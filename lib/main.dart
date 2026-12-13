import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:pennypilot/src/app.dart';
import 'package:pennypilot/src/presentation/providers/theme_provider.dart';
import 'package:pennypilot/src/data/local/database_service.dart';
import 'package:pennypilot/src/presentation/providers/data_providers.dart';
import 'package:workmanager/workmanager.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:pennypilot/src/services/update_service.dart';

@pragma('vm:entry-point')
void callbackDispatcher() {
  Workmanager().executeTask((task, inputData) {
    // Background task handling placeholder
    debugPrint("Native called background task: $task");
    return Future.value(true);
  });
}

Future<void> _scheduleBackgroundTasks() async {
  try {
    await Workmanager().initialize(callbackDispatcher);
    await Workmanager().registerPeriodicTask(
      'subscription-intelligence',
      'subscription-intelligence-task',
      frequency: const Duration(hours: 12),
    );
  } catch (error) {
    debugPrint('Background scheduling failed (${error.runtimeType})');
  }
}

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();

  var stage = 'opening the database';
  try {
    final isar = await DatabaseService().db;
    stage = 'loading settings';
    final prefs = await SharedPreferences.getInstance();
    stage = 'starting services';
    final container = ProviderContainer(
      overrides: [
        sharedPreferencesProvider.overrideWithValue(prefs),
        isarProvider.overrideWithValue(isar),
      ],
    );
    await container.read(startupServiceProvider).initializeApp();

    runApp(UncontrolledProviderScope(
      container: container,
      child: const PennyPilotApp(),
    ));
  } catch (error, stack) {
    // Don't display exception messages that may contain private data.
    debugPrint('Startup failed while $stage (${error.runtimeType})\n$stack');
    runApp(MaterialApp(
      home: Scaffold(
        body: Center(
          child: Padding(
            padding: const EdgeInsets.all(24),
            child: Text(
              'PennyPilot had trouble $stage. Close the app and try again. '
              'Avoid clearing storage or uninstalling, as this can erase your data.',
            ),
          ),
        ),
      ),
    ));
    return;
  }

  WidgetsBinding.instance.addPostFrameCallback((_) {
    unawaited(_scheduleBackgroundTasks());
    unawaited(UpdateService().checkForUpdates().then<void>(
      (_) {},
      onError: (Object _) {},
    ));
  });
}
