import '../data/defaults/default_categories.dart';
import '../data/models/category_model.dart';

String merchantKey(String name) => name
    .toLowerCase()
    .replaceAll('é', 'e')
    .replaceAll(RegExp(r'[^\p{L}\p{N}]+', unicode: true), ' ')
    .trim();

/// Match complete words. A more specific merchant such as Uber Eats takes
/// precedence over a shorter rule, even when a statement uses punctuation.
String? suggestCategory(String merchant, Iterable<CategoryModel> categories,
    Iterable<MerchantCategoryMappingModel> learned) {
  final key = merchantKey(merchant);
  if (key.isEmpty) return null;
  final names = {
    for (final c in categories)
      if (c.isActive) c.id: c.name
  };
  String? result;
  int length = 0;
  bool confirmed = false;
  void consider(String pattern, String? name, bool manual) {
    if (name == null) return;
    final token = merchantKey(pattern);
    if (token.isEmpty || !' $key '.contains(' $token ')) return;
    if (token.length > length ||
        (token.length == length && manual && !confirmed)) {
      result = name;
      length = token.length;
      confirmed = manual;
    }
  }

  for (final rule in learned) {
    consider(rule.merchantName, names[rule.categoryId], rule.userConfirmed);
  }
  for (final group in DefaultCategories.categories) {
    if (categories.isNotEmpty && !names.containsValue(group.name)) continue;
    for (final word in group.keywords) {
      consider(word, group.name, false);
    }
  }
  return result;
}
