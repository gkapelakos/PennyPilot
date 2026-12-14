double? parseAmount(String input) {
  final text = input.trim().replaceAll(',', '.');
  if (!RegExp(r'^(?:\d+\.?\d*|\.\d+)$').hasMatch(text)) return null;
  final amount = double.tryParse(text);
  return amount != null && amount.isFinite && amount > 0 ? amount : null;
}
