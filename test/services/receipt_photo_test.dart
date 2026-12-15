import 'package:flutter_test/flutter_test.dart';
import 'package:pennypilot/src/data/models/transaction_model.dart';
import 'package:pennypilot/src/services/receipt_extraction_service.dart';
import 'package:pennypilot/src/services/receipt_ocr.dart';

void main() {
  final cases = <String, (String, num, String)>{
    'large Indian invoice': ('Shop\nTOTAL:₹1,23,456.78', 123456.78, 'INR'),
    'US grocery': (
      'Harbor Market\nSubtotal 17.50\nTax 1.25\nTOTAL \$18.75\nCash 20.00\nChange 1.25',
      18.75,
      'USD'
    ),
    'bistro': (
      'Cafe\nSous-total 10,20\nTVA 1,80\nTOTAL TTC 12,00 €\nEspèces 50,00\nRendu 38,00',
      12,
      'EUR'
    ),
    'German invoice': (
      'Bäckerei\nZwischensumme 1.000,00\nMwSt 190,00\nGesamtbetrag 1.190,00 EUR',
      1190,
      'EUR'
    ),
    'Greek cafe': (
      'ΑΠΟΔΕΙΞΗ\nΚΑΦΕΝΕΙΟ\nΜΕΡΙΚΟ ΣΥΝΟΛΟ 9,00\nΕΚΠΤΩΣΗ 2,50\nΣΥΝΟΛΟ 6,50 €\nΜΕΤΡΗΤΑ 20,00\nΡΕΣΤΑ 13,50',
      6.50,
      'EUR'
    ),
    'Spanish pharmacy': (
      'Farmacia\nIVA 0,55\nTOTAL A PAGAR 7,25 EUR\nEfectivo 10,00\nCambio 2,75',
      7.25,
      'EUR'
    ),
    'ticket': ('Metro\nTotale 2,50€\nResto 7,50', 2.50, 'EUR'),
    'Brazilian delivery': (
      'Entrega\nTOTAL R\$ 1.274,90\nTroco 25,10',
      1274.90,
      'BRL'
    ),
    'Swiss hotel': (
      "Hotel\nAmount paid CHF 1’207.40\nBalance due 0.00",
      1207.4,
      'CHF'
    ),
    'Indian tax invoice': (
      'Hotel\nCGST 128.00\nSGST 128.00\nकुल ₹1,536.00',
      1536,
      'INR'
    ),
    'Japan': (
      '商店\n小計 1,000\n消費税 100\n合計 ￥1,100\nお預り 5,000\nお釣 3,900',
      1100,
      'JPY'
    ),
    'Korea': ('영수증\n소계 15000\n합계 ₩16,500', 16500, 'KRW'),
    'China': ('便利店\n合计 25.90元\n实付 23.90元', 23.90, 'CNY'),
    'separate lines': (
      'Transit\nGrand Total\n£18.25\nVisa 12.25',
      18.25,
      'GBP'
    ),
    'tip': (
      'Ramen\nTotal 45.00\nTip 9.00\nFinal Total 54.00\nSuggested tip 10.00',
      54,
      'USD'
    ),
    'OCR errors': (
      'Taxi\nFare 2.00\nT0TAL 12.5O\nCard **** 5678',
      12.50,
      'USD'
    ),
    'gas station': ('Gas\n10.01 L @ 2.00\nAMOUNT PAID CA\$20.02', 20.02, 'CAD'),
    'ecommerce': (
      'Shop\nOrder #2938384\nGRAND TOTAL \$1,567.21\nTotal tax 100.00',
      1567.21,
      'USD'
    ),
  };
  test('Mixed Greek and Latin OCR from a printed cafe receipt', () {
    final parsed = parseReceiptPhoto('''ΚΑΦΕΝΕΙΟ

ΑΠΟΔΕΙΞΗ 15/03/2026
ΕΛΛΗΝΙΚΟΣ 2,50
ΣΟΚΟΛΑΤΑ 4,00
ΣΥΝΟΛΟ 6,50 €
METPHTA 20,00
PEXTA 13,50
''');
    expect(parsed.rawMerchantName, 'ΚΑΦΕΝΕΙΟ');
    expect(parsed.totalAmount, 6.50);
    expect(parsed.lineItems.length, 2);
    expect(parsed.date, DateTime(2026, 3, 15));
    expect(parsed.prices.length, 3);
  });
  for (final entry in cases.entries) {
    test('Printed total and currency • ${entry.key}', () {
      final (text, amount, code) = entry.value;
      final r = parseReceiptPhoto(text);
      expect(r.totalAmount, amount);
      expect(r.currency, code);
      expect(r.amountConfidence, ConfidenceLevel.high);
      expect(r.refund, isFalse);
    });
  }
  test('Day order, valid calendar dates, and merchant below a heading', () {
    final r = parseReceiptPhoto(
        'RECEIPT\n2025-02-29\n** Sea Salt **\n03/04/25\nTOTAL 12.50 €');
    expect(r.date, DateTime(2025, 4, 3));
    expect(r.merchantName, 'Sea Salt');
    expect(parseReceiptPhoto('Mar 3, 2025').date, DateTime(2025, 3, 3));
    expect(parseReceiptPhoto('15-Dec-2025').date, DateTime(2025, 12, 15));
    expect(parseReceiptPhoto('03/04/25').date, DateTime(2025, 3, 4));
    expect(parseReceiptPhoto('2026-03-17 09:42').date, DateTime(2026, 3, 17));
    expect(parseReceiptPhoto('31.12.2025').date, DateTime(2025, 12, 31));
    expect(parseReceiptPhoto('30.02.2025').dateConfidence, ConfidenceLevel.low);
  });
  test('Returns preserve a positive amount and an explicit refund flag', () {
    for (final text in [
      'Total -12.50',
      'REFUND\nTOTAL 12.50',
      'Refund \$12.50'
    ]) {
      final r = parseReceiptPhoto(text);
      expect(r.refund, isTrue);
      expect(r.totalAmount, 12.5);
    }
  });
  test(
      'Do not invent a total from dates, phone numbers, order IDs, card digits or tax',
      () {
    final r = parseReceiptPhoto(
        'Tel 555-145-1350\nOrder #43210\n2025-10-12\nVisa ****1234\nVAT 5% 2.50\nSubtotal 50.00\nChange 10.00');
    expect(r.totalAmount, 0);
    expect(r.prices.map((p) => p.amount), [2.5, 50]);
    expect(r.amountConfidence, ConfidenceLevel.low);
    expect(parseReceiptPhoto('').merchantName, isEmpty);
  });
  test(
      'Read columns in row order despite skew, report conflicting totals for review',
      () {
    ReceiptFragment box(String s, double x, double y) =>
        (text: s, x: x, y: y, height: 18, angle: 5);
    final text = assembleRows([
      box('6.00', 400, 55),
      box('Total', 0, 50),
      box('Coffee', 0, 20),
      box('6.25', 400, 85)
    ]);
    expect(text, 'Coffee 6.00\nTotal 6.25');
    final r = parseReceiptPhoto('$text\nTotal 7.00');
    expect(r.amountConfidence, isNot(ConfidenceLevel.high));
    expect(r.lineItems.single.description, 'Coffee');
    expect(r.prices.last.amount, 7);
  });
}
