import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../data/defaults/default_categories.dart';
import '../../data/models/category_model.dart';
import '../../localization/generated/app_localizations.dart';
import '../../services/merchant_match.dart';
import '../providers/data_providers.dart';
import 'category_symbol.dart';
import 'choice_field.dart';

class MerchantCategories {
  final List<CategoryModel> categories;
  final List<MerchantCategoryMappingModel> mappings;

  MerchantCategories(WidgetRef ref)
      : categories = ref.watch(categoriesProvider).valueOrNull ?? const [],
        mappings = ref.watch(merchantRulesProvider).valueOrNull ?? const [];

  Map<String, int> get ids => {
        for (final c in categories)
          if (c.isActive) c.name: c.id
      };
  String? suggest(String merchant) =>
      suggestCategory(merchant, categories, mappings);

  Map<String, String> choices(String other,
      {bool income = false, String? current}) {
    final names = <String>{
      if (income) ...[
        'Salary',
        'Freelance',
        'Investments',
        'Refunds',
        'Gifts'
      ] else ...[
        if (categories.isEmpty)
          ...DefaultCategories.categories.map((c) => c.name),
        ...ids.keys,
        'Housing',
        'Travel'
      ],
      other,
      if (current != null) current,
    };
    return {for (final n in names) n: n};
  }
}

class CategoryField extends StatelessWidget {
  final String current;
  final Map<String, String> choices;
  final ValueChanged<String> onChanged;
  final bool suggested;
  const CategoryField(
      {super.key,
      required this.current,
      required this.choices,
      required this.onChanged,
      this.suggested = false});
  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context)!;
    return ChoiceField<String>(
        label: suggested ? l.suggestedCategory : l.category,
        value: current,
        options: choices,
        onChanged: onChanged,
        icon: categorySymbol(current).$1,
        leading: (name) => CategorySymbol(name));
  }
}
