import 'package:workmanager/workmanager.dart';
import '../data/local/database_service.dart';
import 'categorization_service.dart';
import 'subscription_intelligence_service.dart';

@pragma('vm:entry-point')
void callbackDispatcher() {
  Workmanager().executeTask((task, inputData) async {
    if (task != 'subscription-intelligence-task') return true;
    try {
      final db = await DatabaseService().db;
      try {
        await SubscriptionIntelligenceService(db, CategorizationService(db))
            .detectSubscriptions();
      } finally {
        await db.close();
      }
      return true;
    } catch (_) {
      return false;
    }
  });
}
