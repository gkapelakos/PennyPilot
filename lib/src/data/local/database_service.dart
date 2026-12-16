import 'dart:io';
import 'object_store.dart';
import 'vault.dart';
import 'package:isar_community/isar.dart';
import 'package:path_provider/path_provider.dart';
import 'package:logging/logging.dart';

import 'package:pennypilot/src/data/models/transaction_model.dart';
import 'package:pennypilot/src/data/models/subscription_model.dart';
import 'package:pennypilot/src/data/models/receipt_line_item_model.dart';
import 'package:pennypilot/src/data/models/extraction_metadata_model.dart';
import 'package:pennypilot/src/data/models/merchant_normalization_rule_model.dart';
import 'package:pennypilot/src/data/models/email_sender_preference_model.dart';
import 'package:pennypilot/src/data/models/category_model.dart';
import 'package:pennypilot/src/data/models/budget_model.dart';

class DatabaseService {
  late Future<Isar> db;
  final String? _directory;
  final _logger = Logger('DatabaseService');

  DatabaseService([this._directory]) {
    db = _initDb();
  }

  Future<Isar> _initDb() async {
    final path = _directory ?? (await getApplicationDocumentsDirectory()).path;

    if (!Platform.isAndroid || _directory != null) return legacy(path);
    final key = await Vault.key(path);
    return openEncrypted(path, key);
  }

  static Future<Isar> legacy(String path) => Isar.open([
        TransactionModelSchema,
        SubscriptionModelSchema,
        ReceiptLineItemModelSchema,
        ExtractionMetadataModelSchema,
        MerchantNormalizationRuleModelSchema,
        EmailSenderPreferenceModelSchema,
        CategoryModelSchema,
        MerchantCategoryMappingModelSchema,
        BudgetModelSchema,
        SpendingSplitModelSchema,
      ], directory: path);

  static Future<ObjectStore> openEncrypted(String path, String key) async {
    final file = File('$path/default.isar');
    final db = Vault.connect('$path/objects.cipher', key);
    final store = ObjectStore(db);
    try {
      store
        ..register(TransactionModelSchema)
        ..register(SubscriptionModelSchema)
        ..register(ReceiptLineItemModelSchema)
        ..register(ExtractionMetadataModelSchema)
        ..register(MerchantNormalizationRuleModelSchema)
        ..register(EmailSenderPreferenceModelSchema)
        ..register(CategoryModelSchema)
        ..register(MerchantCategoryMappingModelSchema)
        ..register(BudgetModelSchema)
        ..register(SpendingSplitModelSchema)
        ..finishRegistration();
      if (db.userVersion == 0) {
        final old = file.existsSync() ? await legacy(path) : null;
        try {
          await store.writeTxn(() async {
            if (db.userVersion != 0) return;
            if (old != null) {
              Future<void> copy<T>(IsarCollection<T> source) async {
                final target = store.collection<T>();
                final count = await source.count();
                for (var offset = 0; offset < count; offset += 256) {
                  final batch =
                      await source.where().offset(offset).limit(256).findAll();
                  await target.putAll(batch);
                  await store.verifyBatch(batch);
                }
                if (await target.count() != count) {
                  throw StateError('Collection migration failed');
                }
              }

              await copy(old.collection<TransactionModel>());
              await copy(old.collection<SubscriptionModel>());
              await copy(old.collection<ReceiptLineItemModel>());
              await copy(old.collection<ExtractionMetadataModel>());
              await copy(old.collection<MerchantNormalizationRuleModel>());
              await copy(old.collection<EmailSenderPreferenceModel>());
              await copy(old.collection<CategoryModel>());
              await copy(old.collection<MerchantCategoryMappingModel>());
              await copy(old.collection<BudgetModel>());
              await copy(old.collection<SpendingSplitModel>());
            }
            db.userVersion = 1;
          });
        } finally {
          if (old != null) await old.close();
        }
      }
      if (file.existsSync()) {
        final check = Vault.connect('$path/objects.cipher', key);
        try {
          if (check.userVersion != 1 ||
              check.select('PRAGMA integrity_check').single.values.single !=
                  'ok') {
            throw StateError('Unable to verify encrypted database');
          }
        } finally {
          check.dispose();
        }
        await file.delete();
      }
      return store;
    } catch (_) {
      await store.close();
      rethrow;
    }
  }

  Future<void> wipeData() async {
    final isar = await db;
    await isar.writeTxn(() async {
      await isar.clear();
    });
    _logger.info('Database wiped');
  }

  /// Reset only financial data, preserving categories and settings
  /// This does NOT remove auth tokens - those are in secure storage
  Future<void> resetFinancialData() async {
    final isar = await db;
    await isar.writeTxn(() async {
      // Clear financial data
      await isar.transactionModels.clear();
      await isar.subscriptionModels.clear();
      await isar.receiptLineItemModels.clear();
      await isar.extractionMetadataModels.clear();

      // Clear system-generated merchant rules (keep user-defined ones)
      await isar.merchantNormalizationRuleModels
          .where()
          .filter()
          .isUserDefinedEqualTo(false)
          .deleteAll();

      // Clear email sender preferences
      await isar.emailSenderPreferenceModels.clear();

      // Categories are preserved
      // Auth tokens in secure storage are NOT touched
    });
    _logger.info('Financial data reset - categories and auth preserved');
  }

  Future<void> resetAIUnderstanding() async {
    final isar = await db;
    await isar.writeTxn(() async {
      // Clear derived metadata but keep raw transaction data
      await isar.extractionMetadataModels.clear();
      await isar.merchantNormalizationRuleModels
          .where()
          .filter()
          .isUserDefinedEqualTo(false)
          .deleteAll();

      // Reset confidence scores in transactions
      final transactions = await isar.transactionModels.where().findAll();
      for (var transaction in transactions) {
        transaction.extractionConfidence = ConfidenceLevel.low;
        transaction.hasLineItems = false;
        await isar.transactionModels.put(transaction);
      }
    });
    _logger.info('AI understanding reset - raw data preserved');
  }

  Future<String> getDatabasePath() async {
    final dir = await getApplicationDocumentsDirectory();
    return Platform.isAndroid
        ? '${dir.path}/objects.cipher'
        : '${dir.path}/default.isar';
  }
}
