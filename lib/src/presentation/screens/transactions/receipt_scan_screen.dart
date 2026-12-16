import '../../../core/parse_amount.dart';
import '../../widgets/merchant_category.dart';
import '../../widgets/choice_field.dart';
import '../../../localization/generated/app_localizations.dart';
import 'dart:io';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:image_picker/image_picker.dart';
import 'package:flutter/services.dart';
import 'package:path_provider/path_provider.dart';
import '../../../services/receipt_ocr.dart';
import 'package:pennypilot/src/presentation/providers/data_providers.dart';
import 'package:pennypilot/src/services/receipt_extraction_service.dart';
import 'package:intl/intl.dart';
import 'package:pennypilot/src/data/models/transaction_model.dart';
import 'package:pennypilot/src/data/models/receipt_line_item_model.dart';
import 'package:pennypilot/src/presentation/providers/app_state_provider.dart';

class ReceiptScanScreen extends ConsumerStatefulWidget {
  const ReceiptScanScreen({super.key});

  @override
  ConsumerState<ReceiptScanScreen> createState() => _ReceiptScanScreenState();
}

class _ReceiptScanScreenState extends ConsumerState<ReceiptScanScreen> {
  final ImagePicker _picker = ImagePicker();
  final _amount = TextEditingController();
  ReceiptScript _script = ReceiptScript.auto;
  String _text = '';
  String? _error;
  bool _sample = false;
  bool _busy = false;
  bool _isSaving = false;
  ExtractionResult? _result;
  File? _image;
  String? _category;

  @override
  void dispose() {
    _amount.dispose();
    super.dispose();
  }

  Future<void> _scan(
      {ImageSource? source, bool sample = false, bool retry = false}) async {
    if (_busy || _isSaving) return;
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      final File photo;
      if (retry) {
        photo = _image!;
      } else if (sample) {
        final data = await rootBundle.load('assets/sample_receipt.png');
        photo =
            File('${(await getTemporaryDirectory()).path}/sample_receipt.png');
        await photo.writeAsBytes(
            data.buffer.asUint8List(data.offsetInBytes, data.lengthInBytes));
      } else {
        final file = await _picker.pickImage(
            source: source!, maxWidth: 2800, maxHeight: 2800);
        if (file == null) return;
        photo = File(file.path);
      }
      if (!mounted) return;
      final currency = ref.read(appStateProvider).currencyCode;
      final language = Localizations.localeOf(context).languageCode;
      final phoneLanguage =
          WidgetsBinding.instance.platformDispatcher.locale.languageCode;
      final scriptLanguage = const ['zh', 'ko', 'ja', 'hi', 'mr', 'ne', 'el']
              .contains(phoneLanguage)
          ? phoneLanguage
          : language;
      final service = ref.read(receiptExtractionServiceProvider);
      setState(() {
        _image = photo;
        if (!retry) _sample = sample;
        _result = null;
        _text = '';
        _category = null;
      });
      try {
        _text = await recognizeReceipt(
            photo.path, _script, scriptLanguage, currency);
        if (!mounted) return;
        _result = await service.extractReceiptFromOCRText(_text,
            preferredCurrency: currency);
      } catch (error) {
        debugPrint('ReceiptOCR review failed (${error.runtimeType})');
        _result = _text.isEmpty
            ? ExtractionResult()
            : parseReceiptPhoto(_text, preferredCurrency: currency);
      }
      if (!mounted) return;
      if (_text.trim().isEmpty) {
        _error =
            'No text found. Try another script or a clearer photo, or enter the details below.';
      }
      _amount.text = _result!.totalAmount > 0
          ? _result!.totalAmount.toStringAsFixed(2)
          : '';
    } catch (_) {
      if (mounted) {
        _error =
            'Could not open the image. Check permissions or choose a photo from your gallery.';
      }
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _date() async {
    final result = _result!;
    final selected = await showDatePicker(
        context: context,
        initialDate: result.date,
        firstDate: DateTime(1900),
        lastDate: DateTime(DateTime.now().year + 2));
    if (mounted && selected != null) {
      setState(() {
        result.date = selected;
        result.dateConfidence = ConfidenceLevel.high;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final locked = _busy || _isSaving;
    return Scaffold(
      appBar: AppBar(title: Text(AppLocalizations.of(context)!.scanReceipt)),
      body: SafeArea(
          child: SingleChildScrollView(
        padding: const EdgeInsets.all(16),
        child:
            Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          if (_image == null) ...[
            Text(
                'Keep the store name, date and total in view. Your photo is read on this device.',
                style: theme.textTheme.bodyLarge),
            const SizedBox(height: 20)
          ] else
            Material(
                color: theme.colorScheme.surfaceContainerHighest,
                borderRadius: BorderRadius.circular(18),
                clipBehavior: Clip.antiAlias,
                child: InkWell(
                    onTap: () => showDialog<void>(
                        context: context,
                        builder: (ctx) => Dialog.fullscreen(
                            child: Scaffold(
                                appBar: AppBar(),
                                body: Center(
                                    child: InteractiveViewer(
                                        maxScale: 12,
                                        child: Image.file(_image!)))))),
                    child: Stack(alignment: Alignment.center, children: [
                      Image.file(_image!,
                          height: 146,
                          fit: BoxFit.contain,
                          cacheHeight: 520,
                          errorBuilder: (_, __, ___) =>
                              const Icon(Icons.broken_image_outlined)),
                      const Positioned(
                          bottom: 12,
                          right: 12,
                          child: Icon(Icons.zoom_in_rounded)),
                    ]))),
          const SizedBox(height: 14),
          if (Platform.isAndroid) ...[
            ChoiceField<ReceiptScript>(
                label: 'Receipt script',
                value: _script,
                icon: Icons.translate,
                options: {
                  for (final script in ReceiptScript.values)
                    script: script.label
                },
                onChanged: locked ? null : (v) => setState(() => _script = v)),
            const SizedBox(height: 12)
          ],
          Wrap(
              alignment: WrapAlignment.center,
              spacing: 10,
              runSpacing: 6,
              children: [
                FilledButton.icon(
                    onPressed:
                        locked ? null : () => _scan(source: ImageSource.camera),
                    icon: const Icon(Icons.camera_alt_outlined),
                    label: const Text('Camera')),
                OutlinedButton.icon(
                    onPressed: locked
                        ? null
                        : () => _scan(source: ImageSource.gallery),
                    icon: const Icon(Icons.photo_library_outlined),
                    label: const Text('Gallery')),
                if (_image == null)
                  TextButton(
                      onPressed: locked ? null : () => _scan(sample: true),
                      child: const Text('Try a sample receipt'))
                else if (Platform.isAndroid)
                  TextButton(
                      onPressed: locked ? null : () => _scan(retry: true),
                      child: const Text('Read again')),
              ]),
          if (_error != null)
            Padding(
                padding: const EdgeInsets.only(top: 12),
                child: Text(_error!,
                    style: TextStyle(color: theme.colorScheme.error))),
          const SizedBox(height: 16),
          if (_busy)
            const LinearProgressIndicator()
          else if (_result != null)
            AbsorbPointer(
                absorbing: _isSaving, child: _buildResultCard(context)),
        ]),
      )),
    );
  }

  Widget _buildResultCard(BuildContext context) {
    final preferred = ref.watch(appStateProvider).currencyCode;
    final appCurrency = _result!.currency ?? preferred;
    final l = AppLocalizations.of(context)!;
    final book = MerchantCategories(ref);
    final suggestion =
        _result!.refund ? 'Refunds' : book.suggest(_result!.merchantName);
    final name = _category ?? suggestion ?? l.other;
    final currencies = {appCurrency, ...currencyNames.keys};

    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(_sample ? 'Sample · Preview only' : 'Review receipt',
                style: Theme.of(context).textTheme.titleLarge),
            const SizedBox(height: 14),
            if (_result!.amountConfidence != ConfidenceLevel.high)
              const Padding(
                  padding: EdgeInsets.only(bottom: 12),
                  child: Text('Check the total against the photo.')),
            TextFormField(
                initialValue: _result!.merchantName,
                decoration: InputDecoration(labelText: l.merchantLabel),
                onChanged: (v) =>
                    setState(() => _result!.merchantName = v.trim())),
            const SizedBox(height: 12),
            InkWell(
                onTap: _date,
                child: InputDecorator(
                    decoration: InputDecoration(
                        labelText:
                            _result!.dateConfidence == ConfidenceLevel.low
                                ? 'Date · assumed today'
                                : l.date,
                        suffixIcon: const Icon(Icons.calendar_today_outlined)),
                    child: Text(DateFormat.yMMMd().format(_result!.date)))),
            const SizedBox(height: 12),
            Row(children: [
              Expanded(
                  child: TextFormField(
                      controller: _amount,
                      keyboardType:
                          const TextInputType.numberWithOptions(decimal: true),
                      decoration: InputDecoration(
                          labelText: l.amount,
                          errorText: _result!.totalAmount <= 0
                              ? l.invalidAmount
                              : null),
                      onChanged: (v) => setState(
                          () => _result!.totalAmount = parseAmount(v) ?? 0))),
              const SizedBox(width: 8),
              SizedBox(
                  width: 104,
                  child: ChoiceField(
                      label: l.selectCurrency,
                      compact: true,
                      value: appCurrency,
                      options: {for (final code in currencies) code: code},
                      description: currencyDescription,
                      onChanged: (v) => setState(() => _result!.currency = v)))
            ]),
            const SizedBox(height: 12),
            if (_result!.prices.isNotEmpty)
              TextButton.icon(
                  icon: const Icon(Icons.receipt_long_outlined),
                  label: const Text('Choose a printed amount'),
                  onPressed: () async {
                    final prices = _result!.prices;
                    final index = await showChoices<int>(context,
                        label: 'Printed amounts',
                        value: null,
                        options: {
                          for (final (i, p) in prices.indexed) i: p.row
                        },
                        description: (i) =>
                            prices[i].amount.toStringAsFixed(2));
                    if (mounted && index != null) {
                      setState(() {
                        _result!.totalAmount = prices[index].amount;
                        _amount.text = prices[index].amount.toStringAsFixed(2);
                      });
                    }
                  }),
            CategoryField(
                current: name,
                choices: book.choices(l.other,
                    current: name, income: _result!.refund),
                suggested: _category == null && suggestion != null,
                onChanged: (v) => setState(() => _category = v)),
            SwitchListTile.adaptive(
                contentPadding: EdgeInsets.zero,
                title: const Text('Refund'),
                subtitle: const Text('Record as income'),
                value: _result!.refund,
                onChanged: (v) => setState(() {
                      _result!.refund = v;
                      _category = null;
                    })),
            if (_text.isNotEmpty)
              ExpansionTile(
                  tilePadding: EdgeInsets.zero,
                  title: const Text('Text from photo'),
                  expandedCrossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [SelectableText(_text)]),
            const SizedBox(height: 16),
            if (!_sample)
              SizedBox(
                width: double.infinity,
                child: FilledButton(
                  onPressed: _isSaving ||
                          _result!.merchantName.isEmpty ||
                          _result!.totalAmount <= 0
                      ? null
                      : () async {
                          setState(() => _isSaving = true);
                          try {
                            final isar = ref.read(isarProvider);
                            final categorizationService =
                                ref.read(categorizationServiceProvider);

                            final categoryId = book.ids[name];
                            final newTransaction = TransactionModel()
                              ..merchantName = _result!.merchantName
                              ..rawMerchantName = _result!.rawMerchantName
                              ..amount = _result!.totalAmount
                              ..currency = appCurrency
                              ..subtotalAmount = _result!.subtotalAmount
                              ..taxAmount = _result!.taxAmount
                              ..tipAmount = _result!.tipAmount
                              ..discountAmount = _result!.discountAmount
                              ..date = _result!.date
                              ..createdAt = DateTime.now()
                              ..origin = TransactionOrigin.imported
                              ..kind = _result!.refund
                                  ? TransactionKind.income
                                  : TransactionKind.expense
                              ..extractionConfidence =
                                  _result!.overallConfidence
                              ..hasLineItems = _result!.hasLineItems
                              ..category = name
                              ..categoryId = categoryId;

                            // Save transaction and its line items in a single transaction
                            await isar.writeTxn(() async {
                              final savedId = await isar.transactionModels
                                  .put(newTransaction);

                              if (!_result!.refund &&
                                  _category != null &&
                                  categoryId != null) {
                                await categorizationService.rememberCategory(
                                    newTransaction.merchantName, categoryId);
                              }
                              // Save line items if present
                              if (_result!.hasLineItems) {
                                for (var item in _result!.lineItems) {
                                  final lineItem = ReceiptLineItemModel()
                                    ..transactionId = savedId
                                    ..description = item.description
                                    ..amount = item.amount
                                    ..type = item.type
                                    ..order = item.order
                                    ..createdAt = DateTime.now();

                                  await isar.receiptLineItemModels
                                      .put(lineItem);
                                }
                              }
                            });

                            if (context.mounted) {
                              ScaffoldMessenger.of(context).showSnackBar(
                                const SnackBar(
                                    content: Text(
                                        'Transaction saved successfully!')),
                              );
                              Navigator.of(context).pop();
                            }
                          } catch (_) {
                            if (context.mounted) {
                              ScaffoldMessenger.of(context).showSnackBar(
                                SnackBar(
                                  content: Text(AppLocalizations.of(context)!
                                      .entryFailed),
                                  duration: const Duration(seconds: 5),
                                ),
                              );
                            }
                          } finally {
                            if (mounted) setState(() => _isSaving = false);
                          }
                        },
                  child: _isSaving
                      ? const SizedBox(
                          width: 20,
                          height: 20,
                          child: CircularProgressIndicator(
                            strokeWidth: 2,
                            color: Colors.white,
                          ),
                        )
                      : const Text('Import Transaction'),
                ),
              ),
          ],
        ),
      ),
    );
  }
}
