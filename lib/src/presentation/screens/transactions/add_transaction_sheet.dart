import '../../widgets/merchant_category.dart';
import '../../widgets/choice_field.dart';
import '../../../core/parse_amount.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';
import '../../../data/models/transaction_model.dart';
import '../../../localization/generated/app_localizations.dart';
import '../../providers/app_state_provider.dart';
import '../../providers/currency_provider.dart';
import '../../providers/data_providers.dart';

class AddTransactionSheet extends ConsumerStatefulWidget {
  final DateTime? initialDate;
  final String? currency;
  const AddTransactionSheet({super.key, this.initialDate, this.currency});

  @override
  ConsumerState<AddTransactionSheet> createState() =>
      _AddTransactionSheetState();
}

class _AddTransactionSheetState extends ConsumerState<AddTransactionSheet> {
  final form = GlobalKey<FormState>();
  final amount = TextEditingController();
  final merchant = TextEditingController();
  final notes = TextEditingController();
  late DateTime date = widget.initialDate ?? DateTime.now();
  late String currency =
      widget.currency ?? ref.read(appStateProvider).currencyCode;
  bool income = false,
      recurring = false,
      busy = false,
      convert = false,
      failed = false;
  String? category;

  @override
  void dispose() {
    amount.dispose();
    merchant.dispose();
    notes.dispose();
    super.dispose();
  }

  Future<void> save(
      Map<String, int> categories, String name, double? rate) async {
    if (busy || !form.currentState!.validate()) return;
    final value = parseAmount(amount.text)!;
    final preferred = ref.read(appStateProvider).currencyCode;
    final converting = convert && rate != null;
    final l = AppLocalizations.of(context)!;
    final entry = TransactionModel()
      ..kind = income ? TransactionKind.income : TransactionKind.expense
      ..origin = TransactionOrigin.manual
      ..merchantName = merchant.text.trim()
      ..rawMerchantName = merchant.text.trim()
      ..amount = converting ? value * rate : value
      ..currency = converting ? preferred : currency
      ..date = date
      ..category = name
      ..categoryId = categories[name]
      ..notes = notes.text.trim().isEmpty ? null : notes.text.trim()
      ..isRecurring = recurring
      ..userVerified = true
      ..extractionConfidence = ConfidenceLevel.high
      ..createdAt = DateTime.now()
      ..updatedAt = DateTime.now();
    setState(() {
      busy = true;
      failed = false;
    });
    try {
      final db = ref.read(isarProvider);
      final service = ref.read(categorizationServiceProvider);
      await db.writeTxn(() async {
        await db.transactionModels.put(entry);
        if (!income && category != null && entry.categoryId != null) {
          await service.rememberCategory(entry.merchantName, entry.categoryId!);
        }
      });
    } catch (_) {
      if (mounted) {
        setState(() {
          busy = false;
          failed = true;
        });
      }
      return;
    }
    if (!mounted) return;
    ScaffoldMessenger.of(context)
        .showSnackBar(SnackBar(content: Text(l.transactionRecorded)));
    Navigator.pop(context);
  }

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context)!;
    final theme = Theme.of(context);
    final preferred = ref.watch(appStateProvider).currencyCode;
    final book = MerchantCategories(ref);
    final suggestion = income ? null : book.suggest(merchant.text);
    final current = category ?? suggestion ?? l.other;
    final rates = ref.watch(exchangeRatesProvider).valueOrNull ?? {};
    final codes = {
      preferred,
      for (final c in popularCurrencies) c.code,
      currency,
      ...rates.keys
    };
    final from = rates[currency], to = rates[preferred];
    final rate =
        preferred != currency && from is num && to is num && from > 0 && to > 0
            ? to / from
            : null;
    final value = parseAmount(amount.text);
    return SafeArea(
        child: Padding(
            padding: EdgeInsets.fromLTRB(
                20, 0, 20, MediaQuery.viewInsetsOf(context).bottom + 12),
            child: Form(
                key: form,
                child: Column(
                    mainAxisSize: MainAxisSize.min,
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      Flexible(
                          child: SingleChildScrollView(
                              keyboardDismissBehavior:
                                  ScrollViewKeyboardDismissBehavior.onDrag,
                              padding: const EdgeInsets.only(bottom: 12),
                              child: Column(
                                  crossAxisAlignment:
                                      CrossAxisAlignment.stretch,
                                  children: [
                                    SegmentedButton<bool>(
                                        showSelectedIcon: false,
                                        segments: [
                                          ButtonSegment(
                                              value: false,
                                              label: Text(l.expense),
                                              icon: const Icon(
                                                  Icons.north_east_rounded,
                                                  size: 17)),
                                          ButtonSegment(
                                              value: true,
                                              label: Text(l.income),
                                              icon: const Icon(
                                                  Icons.south_west_rounded,
                                                  size: 17)),
                                        ],
                                        selected: {income},
                                        onSelectionChanged: (v) => setState(() {
                                              income = v.single;
                                              category = null;
                                            })),
                                    const SizedBox(height: 20),
                                    Row(
                                        crossAxisAlignment:
                                            CrossAxisAlignment.start,
                                        children: [
                                          Expanded(
                                              child: TextFormField(
                                                  controller: amount,
                                                  autofocus: true,
                                                  textInputAction:
                                                      TextInputAction.next,
                                                  keyboardType:
                                                      const TextInputType
                                                          .numberWithOptions(
                                                          decimal: true),
                                                  style: theme
                                                      .textTheme.headlineSmall,
                                                  decoration: InputDecoration(
                                                      labelText: l.amount,
                                                      hintText: '0.00'),
                                                  onChanged: (_) =>
                                                      setState(() {}),
                                                  validator: (s) =>
                                                      parseAmount(s ?? '') ==
                                                              null
                                                          ? l.invalidAmount
                                                          : null)),
                                          const SizedBox(width: 10),
                                          SizedBox(
                                              width: 104,
                                              child: ChoiceField<String>(
                                                  label: l.selectCurrency,
                                                  compact: true,
                                                  value: currency,
                                                  options: {
                                                    for (final code in codes)
                                                      code: code
                                                  },
                                                  description:
                                                      currencyDescription,
                                                  onChanged: (v) =>
                                                      setState(() {
                                                        currency = v;
                                                        convert = false;
                                                      }))),
                                        ]),
                                    if (currency != preferred)
                                      if (rate != null && value != null)
                                        SwitchListTile(
                                            contentPadding: EdgeInsets.zero,
                                            title: Text(
                                                '≈ ${NumberFormat.simpleCurrency(name: preferred, locale: l.localeName).format(value * rate)}'),
                                            subtitle: Text(convert
                                                ? l.primaryCurrency
                                                : l.keepCurrency),
                                            value: convert,
                                            onChanged: (v) =>
                                                setState(() => convert = v))
                                      else
                                        Padding(
                                            padding:
                                                const EdgeInsets.only(top: 8),
                                            child: Text(l.keepCurrency)),
                                    const SizedBox(height: 16),
                                    TextFormField(
                                        controller: merchant,
                                        onChanged: (_) => setState(() {}),
                                        decoration: InputDecoration(
                                            labelText: income
                                                ? l.source
                                                : l.merchantLabel,
                                            prefixIcon: const Icon(
                                                Icons.storefront_outlined)),
                                        textCapitalization:
                                            TextCapitalization.words,
                                        validator: (s) =>
                                            s == null || s.trim().isEmpty
                                                ? (income
                                                    ? l.pleaseEnterSource
                                                    : l.pleaseEnterMerchant)
                                                : null),
                                    const SizedBox(height: 16),
                                    CategoryField(
                                        current: current,
                                        choices: book.choices(l.other,
                                            income: income, current: current),
                                        suggested: category == null &&
                                            suggestion != null,
                                        onChanged: (value) =>
                                            setState(() => category = value)),
                                    ListTile(
                                        contentPadding: EdgeInsets.zero,
                                        leading: const Icon(
                                            Icons.calendar_today_outlined),
                                        title: Text(
                                            MaterialLocalizations.of(context)
                                                .formatMediumDate(date)),
                                        trailing: const Icon(
                                            Icons.expand_more_rounded),
                                        onTap: () async {
                                          final day = await showDatePicker(
                                              context: context,
                                              initialDate: date,
                                              firstDate: DateTime(2000),
                                              lastDate: DateTime(2100, 12, 31));
                                          if (mounted && day != null) {
                                            setState(() => date = day);
                                          }
                                        }),
                                    ExpansionTile(
                                        tilePadding: EdgeInsets.zero,
                                        title: Text(l.moreOptions),
                                        children: [
                                          TextFormField(
                                              controller: notes,
                                              decoration: InputDecoration(
                                                  labelText: l.notesOptional)),
                                          SwitchListTile(
                                              contentPadding: EdgeInsets.zero,
                                              title: Text(l.recurring),
                                              value: recurring,
                                              onChanged: (v) => setState(
                                                  () => recurring = v)),
                                        ]),
                                  ]))),
                      if (failed)
                        Text(l.entryFailed,
                            style: TextStyle(color: theme.colorScheme.error)),
                      FilledButton(
                          onPressed:
                              busy ? null : () => save(book.ids, current, rate),
                          child: Text(l.saveTransaction)),
                    ]))));
  }
}
