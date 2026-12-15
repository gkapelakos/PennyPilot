import 'dart:io';
import 'package:flutter_test/flutter_test.dart';
import 'package:isar_community/isar.dart';
import 'package:pennypilot/src/services/budget_service.dart';
import 'package:pennypilot/src/data/models/budget_model.dart';
import 'package:pennypilot/src/data/models/transaction_model.dart';
import 'package:pennypilot/src/data/models/subscription_model.dart';

void main() {
  late Isar isar;
  late BudgetService service;
  late Directory tempDir;

  setUp(() async {
    await Isar.initializeIsarCore(download: true);
    tempDir = await Directory.systemTemp.createTemp('pennypilot_budget_test');
    isar = await Isar.open(
      [
        BudgetModelSchema,
        TransactionModelSchema,
        SubscriptionModelSchema,
        SpendingSplitModelSchema
      ],
      directory: tempDir.path,
    );
    service = BudgetService(isar);
  });

  tearDown(() async {
    await isar.close();
    if (await tempDir.exists()) {
      await tempDir.delete(recursive: true);
    }
  });

  group('BudgetService Tests', () {
    test(
        'Update and remove the monthly limit without deleting category budgets',
        () async {
      await service.setBudget(limitAmount: 80, categoryId: 4);
      await service.setBudget(limitAmount: 500, currency: 'EUR');
      await service.setBudget(limitAmount: 600, currency: 'GBP');
      final budget = await service.getBudget(null);
      expect(budget!.limitAmount, 600);
      expect(budget.currency, 'GBP');
      await service.removeMonthlyBudget();
      expect(await service.getBudget(null), isNull);
      expect((await service.getBudget(4))!.limitAmount, 80);
    });
    test('Set and get total budget', () async {
      await service.setBudget(limitAmount: 1000);
      final budget = await service.getBudget(null);
      expect(budget?.limitAmount, 1000);
    });

    test('calculateSafeToSpend returns correct values', () async {
      final now = DateTime.now();
      final daysInMonth = DateTime(now.year, now.month + 1, 0).day;
      final remainingDays = daysInMonth - now.day + 1;

      await service.setBudget(limitAmount: 1000);

      // Add spending
      await isar.writeTxn(() async {
        await isar.transactionModels.put(TransactionModel()
          ..merchantName = 'Groceries'
          ..amount = 100
          ..date = now
          ..createdAt = now);
      });

      // Add upcoming subscription
      await isar.writeTxn(() async {
        await isar.subscriptionModels.put(SubscriptionModel(
          serviceName: 'Netflix',
          amount: 20,
          nextRenewalDate: now.add(const Duration(days: 1)),
          frequency: SubscriptionFrequency.monthly,
          lifecycleState: SubscriptionLifecycleState.active,
          firstSeenDate: now,
          frequencyConsistency: 100,
          detectionSource: SubscriptionDetectionSource.manual,
          chargeCount: 1,
          createdAt: now,
        ));
      });

      final result = await service.calculateSafeToSpend();

      expect(result.isBudgetSet, isTrue);
      expect(result.spentSoFar, 100);
      expect(result.upcomingSubs, 20);
      expect(result.remainingMonthly, 1000 - 100 - 20);
      expect(result.dailySafeAmount, (1000 - 100 - 20) / remainingDays);
    });

    test('Budget excludes income, other currencies and next month', () async {
      final now = DateTime.now();
      await service.setBudget(limitAmount: 500);
      await isar.writeTxn(() async {
        for (final (kind, code, day) in [
          (TransactionKind.expense, 'EUR', now),
          (TransactionKind.expense, 'USD', now),
          (TransactionKind.income, 'EUR', now),
          (TransactionKind.expense, 'EUR', DateTime(now.year, now.month + 1)),
        ]) {
          await isar.transactionModels.put(TransactionModel()
            ..merchantName = 'Test'
            ..amount = 20
            ..kind = kind
            ..currency = code
            ..date = day
            ..createdAt = now);
        }
      });
      expect(
          (await service.calculateSafeToSpend(currency: 'EUR')).spentSoFar, 20);
      expect(
          (await service.calculateSafeToSpend(
                  currency: 'EUR', monthlyExpenses: 45))
              .remainingMonthly,
          455);
    });

    test('calculateSafeToSpend returns isBudgetSet false when no budget',
        () async {
      final result = await service.calculateSafeToSpend();
      expect(result.isBudgetSet, isFalse);
    });
  });
}
