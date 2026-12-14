import 'merchant_match.dart';
import 'package:isar_community/isar.dart';
import 'package:logging/logging.dart';
import 'package:pennypilot/src/data/models/category_model.dart';
import 'package:pennypilot/src/data/defaults/default_categories.dart';

class CategorizationService {
  final Isar _isar;
  final _logger = Logger('CategorizationService');

  CategorizationService(this._isar);

  /// Initialize default categories in the database
  Future<void> initializeDefaultCategories() async {
    final count = await _isar.categoryModels.count();
    if (count > 0) return;

    await _isar.writeTxn(() async {
      int order = 0;
      for (var catData in DefaultCategories.categories) {
        final category = CategoryModel()
          ..name = catData.name
          ..icon = catData.icon
          ..color = catData.color
          ..isSystem = true
          ..order = order++
          ..isActive = true
          ..transactionCount = 0
          ..createdAt = DateTime.now();

        await _isar.categoryModels.put(category);

        // Also seed mappings for default keywords
        for (var keyword in catData.keywords) {
          final mapping = MerchantCategoryMappingModel()
            ..merchantName = keyword
            ..categoryId = category.id
            ..isAutomatic = true
            ..confidence = 90
            ..userConfirmed = false
            ..createdAt = DateTime.now();

          await _isar.merchantCategoryMappingModels.put(mapping);
        }
      }
    });

    _logger.info(
        'Initialized ${DefaultCategories.categories.length} default categories.');
  }

  /// Categorize a merchant name
  Future<int?> categorizeMerchant(String merchantName) async {
    final categories = await _isar.categoryModels.where().findAll();
    final rules = await _isar.merchantCategoryMappingModels.where().findAll();
    final match = suggestCategory(merchantName, categories, rules);
    return categories
        .where((c) => c.isActive && c.name == match)
        .firstOrNull
        ?.id;
  }

  /// Update mapping after user manually changes a transaction's category
  Future<void> updateUserMapping(String merchantName, int categoryId) async {
    await _isar.writeTxn(() => rememberCategory(merchantName, categoryId));
  }

  // Called in the same Isar transaction as the purchase.
  Future<void> rememberCategory(String merchantName, int categoryId) async {
    final existing = await _isar.merchantCategoryMappingModels
        .filter()
        .merchantNameEqualTo(merchantName, caseSensitive: false)
        .findFirst();

    final mapping = existing ?? MerchantCategoryMappingModel();
    mapping.merchantName = merchantName;
    mapping.categoryId = categoryId;
    mapping.isAutomatic = false;
    mapping.userConfirmed = true;
    mapping.updatedAt = DateTime.now();
    if (existing == null) mapping.createdAt = DateTime.now();

    await _isar.merchantCategoryMappingModels.put(mapping);
  }
}
