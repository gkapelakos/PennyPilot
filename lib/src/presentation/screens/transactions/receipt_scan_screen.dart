import '../../../core/parse_amount.dart';
import '../../widgets/merchant_category.dart';
import '../../widgets/choice_field.dart';
import '../../../localization/generated/app_localizations.dart';
import 'dart:io';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:image_picker/image_picker.dart';
import 'package:google_mlkit_text_recognition/google_mlkit_text_recognition.dart';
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
  final TextRecognizer _textRecognizer = TextRecognizer();

  bool _isProcessing = false;
  bool _isSaving = false;
  ExtractionResult? _result;
  File? _image;
  String? _category;

  @override
  void dispose() {
    _textRecognizer.close();
    super.dispose();
  }

  Future<void> _pickImage(ImageSource source) async {
    final XFile? photo = await _picker.pickImage(source: source);
    if (photo == null || !mounted) return;

    setState(() {
      _image = File(photo.path);
      _isProcessing = true;
      _result = null;
      _category = null;
    });

    try {
      final inputImage = InputImage.fromFilePath(photo.path);
      final recognizedText = await _textRecognizer.processImage(inputImage);

      if (!mounted) return;
      final extractionService = ref.read(receiptExtractionServiceProvider);
      final result = await extractionService
          .extractReceiptFromOCRText(recognizedText.text);

      if (!mounted) return;
      setState(() {
        _result = result;
        _isProcessing = false;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _isProcessing = false;
      });
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(AppLocalizations.of(context)!.tryAgain)),
        );
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: Text(AppLocalizations.of(context)!.scanReceipt),
      ),
      body: SingleChildScrollView(
        padding: const EdgeInsets.all(16),
        child: Column(
          children: [
            if (_image != null)
              Container(
                height: 200,
                width: double.infinity,
                decoration: BoxDecoration(
                  borderRadius: BorderRadius.circular(12),
                  image: DecorationImage(
                    image: FileImage(_image!),
                    fit: BoxFit.cover,
                  ),
                ),
              )
            else
              Container(
                height: 200,
                width: double.infinity,
                decoration: BoxDecoration(
                  color: Theme.of(context).colorScheme.surfaceContainerHighest,
                  borderRadius: BorderRadius.circular(12),
                ),
                child: const Icon(Icons.receipt_long,
                    size: 64, color: Colors.grey),
              ),
            const SizedBox(height: 24),
            Wrap(
              alignment: WrapAlignment.center,
              spacing: 10,
              runSpacing: 10,
              children: [
                FilledButton.icon(
                  onPressed: _isProcessing || _isSaving
                      ? null
                      : () => _pickImage(ImageSource.camera),
                  icon: const Icon(Icons.camera_alt),
                  label: const Text('Camera'),
                ),
                FilledButton.icon(
                  onPressed: _isProcessing || _isSaving
                      ? null
                      : () => _pickImage(ImageSource.gallery),
                  icon: const Icon(Icons.photo_library),
                  label: const Text('Gallery'),
                ),
              ],
            ),
            const SizedBox(height: 32),
            if (_isProcessing)
              const Column(
                children: [
                  CircularProgressIndicator(),
                  SizedBox(height: 16),
                  Text('Analyzing receipt locally...'),
                ],
              )
            else if (_result != null)
              _buildResultCard(context),
          ],
        ),
      ),
    );
  }

  Widget _buildResultCard(BuildContext context) {
    final preferred = ref.watch(appStateProvider).currencyCode;
    final appCurrency = _result!.currency ?? preferred;
    final l = AppLocalizations.of(context)!;
    final book = MerchantCategories(ref);
    final suggestion = book.suggest(_result!.merchantName);
    final name = _category ?? suggestion ?? l.other;
    final currencies = {appCurrency, ...currencyNames.keys};

    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text('Detected Information',
                style: Theme.of(context).textTheme.titleLarge),
            const Divider(),
            TextFormField(
                initialValue: _result!.merchantName,
                decoration: InputDecoration(labelText: l.merchantLabel),
                onChanged: (v) =>
                    setState(() => _result!.merchantName = v.trim())),
            const SizedBox(height: 12),
            _buildResultRow('Date', DateFormat.yMMMd().format(_result!.date)),
            const SizedBox(height: 12),
            Row(children: [
              Expanded(
                  child: TextFormField(
                      initialValue: _result!.totalAmount > 0
                          ? _result!.totalAmount.toStringAsFixed(2)
                          : '',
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
            CategoryField(
                current: name,
                choices: book.choices(l.other, current: name),
                suggested: _category == null && suggestion != null,
                onChanged: (v) => setState(() => _category = v)),
            const SizedBox(height: 24),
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
                            ..kind = TransactionKind.expense
                            ..extractionConfidence = _result!.overallConfidence
                            ..hasLineItems = _result!.hasLineItems
                            ..category = name
                            ..categoryId = categoryId;

                          // Save transaction and its line items in a single transaction
                          await isar.writeTxn(() async {
                            final savedId = await isar.transactionModels
                                .put(newTransaction);

                            if (_category != null && categoryId != null) {
                              await categorizationService.rememberCategory(
                                  newTransaction.merchantName, categoryId);
                            }
                            // Save line items if present
                            if (_result!.hasLineItems) {
                              // Batch put line items for efficiency?
                              // Isar putAll?
                              // Using loop for now as per original code, but safe.
                              for (var item in _result!.lineItems) {
                                final lineItem = ReceiptLineItemModel()
                                  ..transactionId = savedId
                                  ..description = item.description
                                  ..amount = item.amount
                                  ..type = item.type
                                  ..order = item.order
                                  ..createdAt = DateTime.now();

                                await isar.receiptLineItemModels.put(lineItem);
                              }
                            }
                          });

                          if (context.mounted) {
                            ScaffoldMessenger.of(context).showSnackBar(
                              const SnackBar(
                                  content:
                                      Text('Transaction saved successfully!')),
                            );
                            Navigator.of(context).pop();
                          }
                        } catch (e, stackTrace) {
                          debugPrint('Error saving transaction: $e');
                          debugPrint('Stack trace: $stackTrace');
                          if (context.mounted) {
                            ScaffoldMessenger.of(context).showSnackBar(
                              SnackBar(
                                content: Text(
                                    AppLocalizations.of(context)!.entryFailed),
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

  Widget _buildResultRow(String label, String value) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 8),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Text(label, style: const TextStyle(fontWeight: FontWeight.bold)),
          Flexible(child: Text(value, textAlign: TextAlign.end)),
        ],
      ),
    );
  }
}
