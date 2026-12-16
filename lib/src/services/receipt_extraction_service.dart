import 'package:logging/logging.dart';
import 'package:pennypilot/src/data/models/transaction_model.dart';
import 'package:pennypilot/src/data/models/receipt_line_item_model.dart';
import 'package:pennypilot/src/services/merchant_normalization_service.dart';
import 'package:pennypilot/src/services/llm_extraction_service.dart';

part 'receipt_photo.dart';

class ReceiptExtractionService {
  final MerchantNormalizationService _merchantService;
  final LLMExtractionService? _llmService;
  final _logger = Logger('ReceiptExtractionService');

  ReceiptExtractionService(this._merchantService, [this._llmService]);

  /// Extract receipt data from email content
  Future<ExtractionResult> extractReceiptData({
    required String emailBody,
    required String emailSubject,
    required String emailSender,
    String? emailId,
    bool preview = false,
  }) async {
    final result = ExtractionResult();

    // 1. Try Deterministic Extraction (Regex-based)
    final merchantExtraction =
        _extractMerchant(emailSubject, emailSender, emailBody);
    result.rawMerchantName = merchantExtraction.name;
    result.merchantConfidence = merchantExtraction.confidence;

    final amountExtraction = _extractAmounts(emailBody, emailSubject);
    result.totalAmount = amountExtraction.total;
    result.currency = amountExtraction.currency;
    result.subtotalAmount = amountExtraction.subtotal;
    result.taxAmount = amountExtraction.tax;
    result.discountAmount = amountExtraction.discount;
    result.tipAmount = amountExtraction.tip;
    result.amountConfidence = amountExtraction.confidence;

    final dateExtraction =
        _extractDate(emailBody, emailSubject, result.currency ?? 'USD');
    result.date = dateExtraction.date;
    result.dateConfidence = dateExtraction.confidence;

    final lineItems = _extractLineItems(emailBody);
    result.lineItems = lineItems;
    result.hasLineItems = lineItems.isNotEmpty;

    // 2. If confidence is low, try LLM Extraction
    if (_llmService != null &&
        (result.merchantConfidence == ConfidenceLevel.low ||
            result.totalAmount == 0)) {
      _logger.info('Confidence low, trying LLM extraction...');
      final llmResult =
          await _llmService.extractFromText('$emailSubject\n\n$emailBody');

      if (llmResult != null) {
        _applyLLMResult(result, llmResult);
      }
    }

    // Normalize merchant name
    result.merchantName = await _merchantService
        .normalizeMerchantName(result.rawMerchantName, recordUsage: !preview);

    // Calculate overall confidence
    result.overallConfidence = _calculateOverallConfidence(
      result.merchantConfidence,
      result.amountConfidence,
      result.dateConfidence,
    );

    result.emailSubject = emailSubject;
    result.emailSender = emailSender;
    result.emailId = emailId;

    return result;
  }

  Future<ExtractionResult> extractReceiptFromOCRText(String text,
      {String preferredCurrency = 'USD'}) async {
    final result =
        parseReceiptPhoto(text, preferredCurrency: preferredCurrency);
    result.merchantName = await _merchantService
        .normalizeMerchantName(result.rawMerchantName, recordUsage: false);
    result.overallConfidence = _calculateOverallConfidence(
        result.merchantConfidence,
        result.amountConfidence,
        result.dateConfidence);
    return result;
  }

  void _applyLLMResult(ExtractionResult result, LLMExtractionResult llm) {
    if (llm.merchant != null && llm.merchant!.isNotEmpty) {
      result.rawMerchantName = llm.merchant!;
      result.merchantConfidence = ConfidenceLevel.medium;
    }

    if (llm.amount != null && llm.amount! > 0) {
      result.totalAmount = llm.amount!;
      result.amountConfidence = ConfidenceLevel.medium;
    }

    if (llm.date != null) {
      result.date = llm.date!;
      result.dateConfidence = ConfidenceLevel.medium;
    }

    if (llm.tax != null && llm.tax! > 0) {
      result.taxAmount = llm.tax;
    }

    if (llm.items != null && llm.items!.isNotEmpty) {
      result.lineItems = llm.items!.asMap().entries.map((entry) {
        final idx = entry.key;
        final item = entry.value;
        return LineItemData(
          description: item['description'] as String? ?? 'Unknown Item',
          amount: (item['price'] as num?)?.toDouble() ?? 0.0,
          type: LineItemType.item,
          order: idx,
        );
      }).toList();
      result.hasLineItems = true;
    }
  }

  /// Extract merchant name from email
  MerchantExtraction _extractMerchant(
      String subject, String sender, String body) {
    final senderLower =
        sender.toLowerCase().split('@').last.split('>').first.trim();
    if ((senderLower == 'uber.com' || senderLower.endsWith('.uber.com')) &&
        RegExp(r'uber\s*eats', caseSensitive: false)
            .hasMatch('$sender $subject')) {
      return MerchantExtraction(
          name: 'Uber Eats', confidence: ConfidenceLevel.high);
    }

    // 1. Check for known "Trust List" domains
    final trustList = {
      'uber.com': 'Uber',
      'lyft.com': 'Lyft',
      'amazon': 'Amazon',
      'steampowered.com': 'Steam',
      'netflix.com': 'Netflix',
      'spotify.com': 'Spotify',
      'apple.com': 'Apple',
      'microsoft.com': 'Microsoft',
      'google.com': 'Google',
      'starbucks.com': 'Starbucks',
      'doordash.com': 'DoorDash',
      'ubereats.com': 'Uber Eats',
      'grubhub.com': 'Grubhub',
      'deliveroo.com': 'Deliveroo',
      'railway.app': 'Railway',
      'digitalocean.com': 'DigitalOcean',
      'heroku.com': 'Heroku',
      'vercel.com': 'Vercel',
      'github.com': 'GitHub',
      'stripe.com': 'Stripe',
      'paypal.com': 'PayPal',
      'ebay.com': 'eBay',
      'walmart.com': 'Walmart',
      'target.com': 'Target',
      'bestbuy.com': 'Best Buy',
      'costco.com': 'Costco',
      'bolt.eu': 'Bolt',
      'wolt.com': 'Wolt',
      'foodpanda': 'Foodpanda',
      'airbnb.com': 'Airbnb',
      'booking.com': 'Booking.com',
      'expedia.com': 'Expedia',
      'delta.com': 'Delta Air Lines',
      'united.com': 'United Airlines',
      'ryanair.com': 'Ryanair',
      'easyjet.com': 'EasyJet',
      'openai.com': 'OpenAI',
      'anthropic.com': 'Anthropic',
      'midjourney.com': 'Midjourney',
      'adobe.com': 'Adobe',
      'zoom.us': 'Zoom',
      'slack.com': 'Slack',
      'atlassian.com': 'Atlassian',
      'figma.com': 'Figma',
      'canva.com': 'Canva',
    };

    for (final entry in trustList.entries) {
      if (senderLower == entry.key ||
          senderLower.endsWith('.${entry.key}') ||
          senderLower.split('.').contains(entry.key)) {
        return MerchantExtraction(
          name: entry.value,
          confidence: ConfidenceLevel.high,
        );
      }
    }

    // 2. Try to extract from sender display name
    final nameAndEmailMatch =
        RegExp(r'^"?([^"<]+)"?\s*<([^>]+)>').firstMatch(sender);
    if (nameAndEmailMatch != null) {
      var displayName = nameAndEmailMatch.group(1)!.trim();
      // Clean up quotes
      displayName = displayName.replaceAll('"', '').replaceAll("'", '').trim();

      if (displayName.isNotEmpty &&
          !displayName.contains('@') &&
          ![
            'no-reply',
            'noreply',
            'support',
            'billing',
            'customer',
            'notifications',
            'orders'
          ].contains(displayName.toLowerCase())) {
        return MerchantExtraction(
          name: displayName,
          confidence: ConfidenceLevel.medium,
        );
      }
    }

    // 3. Try to extract from subject
    final subjectPatterns = [
      RegExp(r'receipt from (.*)', caseSensitive: false),
      RegExp(r'your (.*) order', caseSensitive: false),
      RegExp(r'thank you for shopping at (.*)', caseSensitive: false),
      RegExp(r'order confirmation - (.*)', caseSensitive: false),
      RegExp(r'invoice from (.*)', caseSensitive: false),
      RegExp(r'your (.*) invoice', caseSensitive: false),
      RegExp(r'payment to (.*)', caseSensitive: false),
      RegExp(r'^Order #\d+ at (.*)$', caseSensitive: false),
    ];

    for (var pattern in subjectPatterns) {
      final match = pattern.firstMatch(subject);
      if (match != null && match.group(1) != null) {
        var name = match.group(1)!.split('|')[0].split('-')[0].trim();
        name = name.replaceAll(RegExp(r'\s*#\d+.*$'), '').trim();

        if (name.isNotEmpty && name.length < 50) {
          return MerchantExtraction(
            name: name,
            confidence: ConfidenceLevel.high,
          );
        }
      }
    }

    // 4. Fallback to sender domain
    final domainMatch = RegExp(r'@([a-zA-Z0-9-]+)\.').firstMatch(senderLower);
    if (domainMatch != null) {
      final domain = domainMatch.group(1)!;
      if (![
        'gmail',
        'yahoo',
        'outlook',
        'hotmail',
        'icloud',
        'me',
        'live',
        'msn',
        'protonmail',
        'zoho'
      ].contains(domain)) {
        return MerchantExtraction(
          name: _capitalize(domain),
          confidence: ConfidenceLevel.medium,
        );
      }
    }

    return MerchantExtraction(
      name: 'Unknown Merchant',
      confidence: ConfidenceLevel.low,
    );
  }

  /// Extract amounts from email body
  AmountExtraction _extractAmounts(String body, String subject) {
    final extraction = AmountExtraction();

    const value = r'(\d{1,3}(?:[., ]\d{3})+[.,]\d{2}|\d+[.,]\d{2})(?!\d)';
    const symbol = r'(\$|€|£|USD|EUR|GBP|CAD|AUD|CHF)';
    const label =
        r'(?:\b(?:grand total|total(?: due| paid| amount)?|charged|amount(?: paid| due)?|gesamt(?:betrag)?)|σύνολο)\s*[:=-]?\s*';
    final labeled =
        RegExp('$label$symbol?\\s*$value\\s*$symbol?', caseSensitive: false);
    final price =
        RegExp('$symbol\\s*$value|$value\\s*$symbol', caseSensitive: false);
    final total = labeled.allMatches(body).lastOrNull;
    final fallback = price.firstMatch(subject) ??
        (RegExp('receipt|payment|invoice', caseSensitive: false)
                .hasMatch(subject)
            ? price.firstMatch(body)
            : null);
    if (total != null || fallback != null) {
      final amount = total?[2] ?? fallback?[2] ?? fallback![3]!;
      final code = (total == null
              ? (fallback?[1] ?? fallback?[4])
              : (total[1] ?? total[3]))
          ?.toUpperCase();
      extraction.currency =
          const {r'$': 'USD', '€': 'EUR', '£': 'GBP'}[code] ?? code;
      extraction.total = _parseAmount(amount);
      extraction.confidence =
          total == null ? ConfidenceLevel.medium : ConfidenceLevel.high;
    }

    // Some HTML invoices put the currency and price on separate rows or
    // use a localized heading. Accept a clearly labelled total in those cases.
    if (total == null &&
        body.length < 100000 &&
        _money.hasMatch(body.toUpperCase())) {
      final receipt = parseReceiptPhoto(body);
      if (receipt.amountConfidence == ConfidenceLevel.high && !receipt.refund) {
        extraction.total = receipt.totalAmount;
        extraction.currency = receipt.currency;
        extraction.confidence = ConfidenceLevel.high;
      }
    }
    // Look for subtotal/tax/discount/tip
    extraction.subtotal =
        _extractValueNear(body, ['subtotal', 'sub-total', 'items total']);
    extraction.tax =
        _extractValueNear(body, ['tax', 'vat', 'gst', 'sales tax']);
    extraction.discount = _extractValueNear(
        body, ['discount', 'promo', 'savings', 'coupon', 'off']);
    extraction.tip = _extractValueNear(body, ['tip', 'gratuity']);

    return extraction;
  }

  double? _extractValueNear(String body, List<String> keywords) {
    for (var kw in keywords) {
      final pattern = RegExp('$kw:?\\s*(?:\\\$|€|£)?\\s*(-?[0-9,]+\\.[0-9]{2})',
          caseSensitive: false);
      final match = pattern.firstMatch(body);
      if (match != null) {
        return _parseAmount(match.group(1)!);
      }
    }
    return null;
  }

  DateExtraction _extractDate(String body, String subject, String currency) {
    final parsed = _receiptDate('$subject\n$body', currency);
    if (parsed != null &&
        parsed.isBefore(DateTime.now().add(const Duration(days: 1)))) {
      return DateExtraction(date: parsed, confidence: ConfidenceLevel.high);
    }
    return DateExtraction(
        date: DateTime.now(), confidence: ConfidenceLevel.low);
  }

  /// Extract line items from email body
  List<LineItemData> _extractLineItems(String body) {
    final items = <LineItemData>[];

    // This is a simplified version - real implementation would be more sophisticated
    // Look for patterns like "Item Name ... $XX.XX"
    final itemPattern = RegExp(
      r'(.+?)\s+\$?([0-9,]+\.[0-9]{2})',
      multiLine: true,
    );

    final matches = itemPattern.allMatches(body);
    var order = 0;

    for (var match in matches) {
      final description = match.group(1)?.trim();
      final amountStr = match.group(2);

      if (description != null &&
          amountStr != null &&
          description.length < 100) {
        items.add(LineItemData(
          description: description,
          amount: _parseAmount(amountStr),
          type: _inferLineItemType(description),
          order: order++,
        ));
      }
    }

    return items;
  }

  /// Infer line item type from description
  LineItemType _inferLineItemType(String description) {
    final lower = description.toLowerCase();

    if (lower.contains('tax')) return LineItemType.tax;
    if (lower.contains('discount') || lower.contains('coupon')) {
      return LineItemType.discount;
    }
    if (lower.contains('tip') || lower.contains('gratuity')) {
      return LineItemType.tip;
    }
    if (lower.contains('fee') || lower.contains('delivery')) {
      return LineItemType.fee;
    }
    if (lower.contains('subtotal')) return LineItemType.subtotal;
    if (lower.contains('total')) return LineItemType.total;

    return LineItemType.item;
  }

  /// Parse amount string to double
  double _parseAmount(String amount) {
    final decimal =
        amount.lastIndexOf(',') > amount.lastIndexOf('.') ? ',' : '.';
    final cleaned = amount
        .replaceAll(' ', '')
        .replaceAll(decimal == ',' ? '.' : ',', '')
        .replaceAll(',', '.');
    return double.tryParse(cleaned) ?? 0.0;
  }

  String _capitalize(String text) {
    if (text.isEmpty) return text;
    return text[0].toUpperCase() + text.substring(1);
  }

  ConfidenceLevel _calculateOverallConfidence(
    ConfidenceLevel merchant,
    ConfidenceLevel amount,
    ConfidenceLevel date,
  ) {
    final scores = [
      _confidenceToScore(merchant),
      _confidenceToScore(amount),
      _confidenceToScore(date),
    ];

    final average = scores.reduce((a, b) => a + b) / scores.length;

    if (average >= 90) return ConfidenceLevel.high;
    if (average >= 60) return ConfidenceLevel.medium;
    return ConfidenceLevel.low;
  }

  int _confidenceToScore(ConfidenceLevel level) {
    switch (level) {
      case ConfidenceLevel.high:
        return 95;
      case ConfidenceLevel.medium:
        return 75;
      case ConfidenceLevel.low:
        return 50;
    }
  }
}

// Data classes for extraction results

class ExtractionResult {
  String merchantName = '';
  String rawMerchantName = '';
  String? currency;
  double totalAmount = 0.0;
  double? subtotalAmount;
  double? taxAmount;
  double? discountAmount;
  double? tipAmount;
  DateTime date = DateTime.now();
  List<LineItemData> lineItems = [];
  bool hasLineItems = false;
  bool refund = false;
  final prices = <({String row, double amount})>[];

  ConfidenceLevel merchantConfidence = ConfidenceLevel.low;
  ConfidenceLevel amountConfidence = ConfidenceLevel.low;
  ConfidenceLevel dateConfidence = ConfidenceLevel.low;
  ConfidenceLevel overallConfidence = ConfidenceLevel.low;

  String? emailSubject;
  String? emailSender;
  String? emailId;
}

class MerchantExtraction {
  final String name;
  final ConfidenceLevel confidence;

  MerchantExtraction({
    required this.name,
    required this.confidence,
  });
}

class AmountExtraction {
  String? currency;
  double total = 0.0;
  double? subtotal;
  double? tax;
  double? discount;
  double? tip;
  ConfidenceLevel confidence = ConfidenceLevel.low;
}

class DateExtraction {
  final DateTime date;
  final ConfidenceLevel confidence;

  DateExtraction({
    required this.date,
    required this.confidence,
  });
}

class LineItemData {
  final String description;
  final double amount;
  final LineItemType type;
  final int order;

  LineItemData({
    required this.description,
    required this.amount,
    required this.type,
    required this.order,
  });
}
