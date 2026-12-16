part of 'receipt_extraction_service.dart';

// Only interpret prices in context. A bare integer is usually a quantity,
// phone number or card suffix. Treat it as money only with explicit evidence.
final _number = RegExp(
    r"(?<![\d.,/])[-−]?\s*(?:\d{1,3}(?:[ .,'’]\d{3})+|\d{1,2}(?:,\d{2})+,\d{3}|\d+)(?:[.,]\s*[\dOo]{1,2})?(?![\d.,:/%]|\s*%)");
final _namedDate = RegExp(
    r'\b([a-z]{3,9})[ -](\d{1,2}),?[ -](\d{4})\b|\b(\d{1,2})[ -]([a-z]{3,9})[ -](\d{4})\b',
    caseSensitive: false);
final _date =
    RegExp(r'(?<!\d)(\d{4}|\d{1,2})[-./年](\d{1,2})[-./月](\d{4}|\d{2})(?!\d)');
final _money = RegExp(
    r'CA\$|C\$|AU\$|A\$|R\$|HK\$|NZ\$|S\$|US\$|[$€£¥￥₹₩₺₽₫₪฿円元원]|\b(USD|CAD|AUD|INR|NZD|GBP|EUR|CHF|JPY|CNY|BRL|KRW|SGD|HKD|MXN|SEK|PLN|TRY|ZAR|AED|RON|NOK|DKK|HUF|CZK)\b');
String? _currency(String row, String preferred) {
  final token = _money.firstMatch(row)?.group(0);
  if (token == null) return null;
  if (token == r'$') {
    return const ['CAD', 'AUD', 'NZD', 'HKD', 'SGD', 'MXN'].contains(preferred)
        ? preferred
        : 'USD';
  }
  if (token == '¥' || token == '￥') {
    return preferred == 'CNY' || row.contains('元') ? 'CNY' : 'JPY';
  }
  return const {
        r'US$': 'USD',
        r'CA$': 'CAD',
        r'C$': 'CAD',
        r'AU$': 'AUD',
        r'A$': 'AUD',
        r'R$': 'BRL',
        r'HK$': 'HKD',
        r'NZ$': 'NZD',
        r'S$': 'SGD',
        '€': 'EUR',
        '£': 'GBP',
        '₹': 'INR',
        '₽': 'RUB',
        '₩': 'KRW',
        '원': 'KRW',
        '₺': 'TRY',
        '฿': 'THB',
        '₪': 'ILS',
        '₫': 'VND',
        '元': 'CNY',
        '円': 'JPY',
      }[token] ??
      token;
}

DateTime? _receiptDate(String text, String currency) {
  for (final m in _date.allMatches(text)) {
    final iso = m[1]!.length == 4;
    final first = int.parse(m[1]!);
    final second = int.parse(m[2]!);
    final last = int.parse(m[3]!);
    final monthFirst = first <= 12 && (second > 12 || currency == 'USD');
    final year = iso
        ? first
        : last < 100
            ? 2000 + last
            : last;
    final month = iso || !monthFirst ? second : first;
    final day = iso
        ? last
        : monthFirst
            ? second
            : first;
    final parsed = DateTime(year, month, day);
    if (year >= 1990 &&
        year <= DateTime.now().year + 1 &&
        parsed.month == month &&
        parsed.day == day) {
      return parsed;
    }
  }
  const months = [
    'jan',
    'feb',
    'mar',
    'apr',
    'may',
    'jun',
    'jul',
    'aug',
    'sep',
    'oct',
    'nov',
    'dec'
  ];
  for (final m in _namedDate.allMatches(text)) {
    final year = int.parse((m[3] ?? m[6])!);
    final day = int.parse((m[2] ?? m[4])!);
    final month =
        months.indexOf((m[1] ?? m[5])!.toLowerCase().substring(0, 3)) + 1;
    final parsed = DateTime(year, month, day);
    if (year >= 1990 &&
        year <= DateTime.now().year + 1 &&
        parsed.month == month &&
        parsed.day == day) {
      return parsed;
    }
  }
  return null;
}

final _subtotal = RegExp(
    r'SUB[\s-]*T[O0]T|S[O0]US.TOTAL|ZWISCHEN|ΜΕΡΙΚ|ΥΠΟΣΥΝ|小計|小计|소계|उप योग');
final _tax = RegExp(
    r'\b(TAX|VAT|TVA|IVA|GST|HST|MWST|BTW|CGST|SGST)\b|Φ\.?Π\.?Α|消費税|부가세');
final _tip = RegExp(r'\b(TIP|GRATUITY|PROPINA|POURBOIRE|TRINKGELD)\b');
final _discount =
    RegExp(r'DISCOUNT|COUPON|REMISE|SCONTO|AHORRO|DESCONTO|ΕΚΠΤ|SAVINGS');
final _exclude = RegExp(
    r'\b(CASH|CHANGE|TENDERED|RECEIVED|ROUNDING|POINTS|LOYALTY|SUGGESTED|CASHBACK|SAVED|MONNAIE|RENDU|CAMBIO|VUELTO|RÜCKGELD|GEGEBEN|TROCO|RESTO|ESPECES|EFECTIVO|BALANCE REMAINING)\b|ΡΕΣΤΑ|ΜΕΤΡΗΤΑ|METPHTA|PEXTA|預り|釣|找零|거스름');
final _refund = RegExp(
    r'\b(REFUND(ED)?|REIMBURSED|RETURN TOTAL|REMBOURSEMENT|RIMBORSO|REEMBOLSO)\b|ΕΠΙΣΤΡΟΦΗ|返金|退款|환불');
final _grand = RegExp(
    r'GRAND T[O0]TAL|FINAL T[O0]TAL|ORDER TOTAL|TOTAL (TTC|PAID|DUE|CHARGED|A PAGAR|GENERAL|AMOUNT)|AMOUNT (PAID|CHARGED)|NET [ÀA] PAYER|ΠΛΗΡΩΤ|实付|實付|お支払|総合計|결제금액');
final _total = RegExp(
    r'\b(T[O0]TA[L1](E|EN)?|GESAMT(BETRAG)?|SUMME|BRUTTO|IMPORTE|MONTANT|PAID|BETRAG|DUE|PAYABLE|AMOUNT|BILLED|CHARGED|NET PAY|RAZEM|SUMA|TOPLAM|EYNOAO)\b|ΣΥΝΟΛ|ΣYNOΛ|合計|合计|总计|總計|합계|कुल|योग');
final _card = RegExp(
    r'\b(VISA|MASTER\s?CARD|AMEX|CREDIT|DEBIT|CARD|CARTE|KARTE)\b|ΚΑΡΤΑ');
final _header = RegExp(
    r'^(TAX INVOICE|INVOICE|RECEIPT|SALES? RECEIPT|CUSTOMER COPY|MERCHANT COPY|CASH RECEIPT|TICKET|RECHNUNG|QUITTUNG|THANK YOU|WELCOME|DATE|ORDER|TIME|TABLE|CASHIER|TERMINAL|TEL|PHONE|STORE #|REF|WWW\.|HTTP|ΑΠΟΔΕΙΞΗ|領収書|レシート|영수증)|@|\d+ .*(STREET|ROAD|AVE|BLVD|LANE|DRIVE)\b');
final _letters = RegExp(r'\p{L}', unicode: true);

int _score(String s) {
  if (_exclude.hasMatch(s) ||
      _subtotal.hasMatch(s) ||
      _discount.hasMatch(s) ||
      s.contains('TOTAL ITEMS') ||
      s.contains('TOTAL QTY')) {
    return 0;
  }
  if (_refund.hasMatch(s) || _grand.hasMatch(s)) return 5;
  if (_tax.hasMatch(s) && !s.contains('INCL')) return 0;
  if (_tip.hasMatch(s) && !s.contains('TOTAL WITH')) return 0;
  if (_total.hasMatch(s)) return 4;
  if (_card.hasMatch(s) || s.contains('FARE')) return 2;
  return 1;
}

ExtractionResult parseReceiptPhoto(String text,
    {String preferredCurrency = 'USD'}) {
  final result = ExtractionResult();
  final rows = text
      .split('\n')
      .map((s) => s.trim().replaceAll(RegExp(r'\s+'), ' '))
      .where((s) => s.isNotEmpty)
      .toList();
  result.currency =
      _currency(text.toUpperCase(), preferredCurrency) ?? preferredCurrency;
  var best = 0;
  var pending = '';
  var ambiguous = false;
  var refund = false;
  for (final (index, row) in rows.indexed) {
    final upper = row.toUpperCase();
    final numbers = _number.allMatches(upper).toList();
    final prev = pending;
    pending = '';
    if (numbers.isEmpty) {
      if (_score(upper) >= 4 ||
          _subtotal.hasMatch(upper) ||
          _tax.hasMatch(upper)) {
        pending = upper;
      }
      if (_refund.hasMatch(upper)) refund = true;
    }
    var used = false;
    for (final number in numbers.reversed) {
      final token = number[0]!.trim();
      var label = upper.substring(0, number.start).trim();
      if (!_letters.hasMatch(label.replaceAll(_money, '')) && prev.isNotEmpty) {
        label = prev;
      }
      final rank = _score(label);
      final code = _currency(upper, preferredCurrency);
      final decimal = RegExp(r'[.,]\s*[\dO]{1,2}$').hasMatch(token);
      final integer = code != null ||
          rank >= 4 &&
              token.length <= 7 &&
              (const ['JPY', 'KRW', 'VND'].contains(result.currency) ||
                  token.length <= 4 && !label.contains('#'));
      if (!decimal && !integer) continue;
      if (_date.hasMatch(row) && rank < 4) continue;
      final normalized =
          token.replaceAll('O', '0').replaceAll(RegExp(r"[\s’'−-]"), '');
      final split =
          decimal ? normalized.lastIndexOf(RegExp('[.,]')) : normalized.length;
      final value = double.tryParse(
          normalized.substring(0, split).replaceAll(RegExp('[.,]'), '') +
              (decimal ? '.${normalized.substring(split + 1)}' : ''));
      if (value == null || value > 999999999) continue;
      if (value == 0) {
        if (rank >= 4 && !label.contains('BALANCE') && !label.contains('DUE')) {
          best = rank;
          result.totalAmount = 0;
        }
        break;
      }
      used = true;
      final negative = token.startsWith('-') ||
          token.startsWith('−') ||
          label.replaceAll(_money, '').trim().endsWith('-') ||
          label.endsWith('(') && upper.endsWith(')');
      if (!_exclude.hasMatch(label)) {
        result.prices.add((row: row, amount: value));
      }
      if (rank > 0 && (rank > 1 || !negative) && rank >= best) {
        ambiguous = rank == best && result.totalAmount != value;
        best = rank;
        result.totalAmount = value;
        result.currency = code ?? result.currency;
        result.refund = refund || negative || _refund.hasMatch(label);
      }
      if (_subtotal.hasMatch(label)) {
        result.subtotalAmount = value;
      } else if (rank < 4 && _tax.hasMatch(label)) {
        result.taxAmount = value;
      } else if (rank < 4 &&
          _tip.hasMatch(label) &&
          !_exclude.hasMatch(label)) {
        result.tipAmount = value;
      } else if (_discount.hasMatch(label)) {
        result.discountAmount = value;
      } else if (rank == 1 &&
          !negative &&
          _letters.hasMatch(label) &&
          best < 4) {
        result.lineItems.add(LineItemData(
            description: row
                .substring(0, number.start)
                .replaceFirst(RegExp(r'[$€£¥₹]\s*$'), '')
                .trim(),
            amount: value,
            type: LineItemType.item,
            order: index));
      }
      break;
    }
    if (index < 7 &&
        result.rawMerchantName.isEmpty &&
        !used &&
        _letters.hasMatch(row) &&
        !_date.hasMatch(row) &&
        !_namedDate.hasMatch(row) &&
        !_header.hasMatch(upper) &&
        _score(upper) == 1 &&
        !_tax.hasMatch(upper)) {
      result.rawMerchantName =
          row.replaceAll(RegExp(r'^[*#\s=-]+|[*#\s=-]+$'), '');
      result.merchantName = result.rawMerchantName;
      result.merchantConfidence = ConfidenceLevel.medium;
    }
  }
  result.amountConfidence = result.totalAmount == 0
      ? ConfidenceLevel.low
      : best >= 4 && !ambiguous
          ? ConfidenceLevel.high
          : best >= 2
              ? ConfidenceLevel.medium
              : ConfidenceLevel.low;
  result.hasLineItems = result.lineItems.isNotEmpty;
  final date = _receiptDate(text, result.currency!);
  if (date != null) {
    result.date = date;
    result.dateConfidence = ConfidenceLevel.medium;
  }
  return result;
}
