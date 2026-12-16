import 'dart:io';
import 'dart:math' as math;
import 'package:flutter/services.dart';
import 'package:flutter/foundation.dart';
import 'package:google_mlkit_text_recognition/google_mlkit_text_recognition.dart';
import '../data/models/transaction_model.dart';
import 'receipt_extraction_service.dart';

enum ReceiptScript {
  auto('Automatic'),
  latin('Latin', TextRecognitionScript.latin),
  greek('Greek + English'),
  chinese('Chinese', TextRecognitionScript.chinese),
  japanese('Japanese', TextRecognitionScript.japanese),
  korean('Korean', TextRecognitionScript.korean),
  hindi('Devanagari', TextRecognitionScript.devanagiri);

  const ReceiptScript(this.label, [this.model]);
  final String label;
  final TextRecognitionScript? model;
}

typedef ReceiptFragment = ({
  String text,
  double x,
  double y,
  double height,
  double angle
});

// ML Kit often reports the price column as a separate block. Project line
// centers onto the receipt's vertical axis before matching prices to labels.
String assembleRows(List<ReceiptFragment> fragments) {
  if (fragments.isEmpty) return '';
  final angles =
      fragments.map((f) => f.angle).where((a) => a.abs() < 35).toList()..sort();
  final slope = angles.isEmpty
      ? 0.0
      : math.tan(angles[angles.length ~/ 2] * math.pi / 180);
  double position(ReceiptFragment f) => f.y - f.x * slope;
  final sorted = [...fragments]
    ..sort((a, b) => position(a).compareTo(position(b)));
  final rows = <List<ReceiptFragment>>[];
  for (final f in sorted) {
    if (rows.isEmpty ||
        position(f) - position(rows.last.first) >
            0.55 * math.min(f.height, rows.last.first.height)) {
      rows.add([f]);
    } else {
      rows.last.add(f);
    }
  }
  return rows
      .map((row) => (row..sort((a, b) => a.x.compareTo(b.x)))
          .map((f) => f.text)
          .join(' '))
      .join('\n');
}

Future<String> _recognize(String path, ReceiptScript script) async {
  if (Platform.isAndroid) {
    final result = await const MethodChannel('pennypilot/receipt_ocr')
        .invokeMethod<Object>(
            'recognize', {'path': path, 'model': script.name});
    if (result is String) return result;
    return assembleRows([
      for (final row in (result as List).cast<List>())
        (
          text: row[0] as String,
          x: (row[1] as num).toDouble(),
          y: (row[2] as num).toDouble(),
          height: (row[3] as num).toDouble(),
          angle: (row[4] as num).toDouble()
        )
    ]);
  }
  final reader = TextRecognizer(script: script.model!);
  try {
    final output = await reader.processImage(InputImage.fromFilePath(path));
    return assembleRows([
      for (final block in output.blocks)
        for (final line in block.lines)
          (
            text: line.text,
            x: line.boundingBox.center.dx,
            y: line.boundingBox.center.dy,
            height: line.boundingBox.height,
            angle: line.angle ?? 0.0
          )
    ]);
  } finally {
    await reader.close();
  }
}

Future<String> recognizeReceipt(
    String path, ReceiptScript script, String language, String currency) async {
  if (script != ReceiptScript.auto) return _recognize(path, script);
  if (!Platform.isAndroid) return _recognize(path, ReceiptScript.latin);
  final primary = switch (language) {
    'el' => ReceiptScript.greek,
    'zh' => ReceiptScript.chinese,
    'ja' => ReceiptScript.japanese,
    'ko' => ReceiptScript.korean,
    'hi' || 'mr' || 'ne' => ReceiptScript.hindi,
    _ => ReceiptScript.latin,
  };
  final backup = primary == ReceiptScript.latin
      ? ReceiptScript.greek
      : ReceiptScript.latin;
  var best = '';
  var score = 0;
  for (final model in [primary, backup]) {
    try {
      final text = await _recognize(path, model);
      if (text.trim().isEmpty) continue;
      final data = parseReceiptPhoto(text, preferredCurrency: currency);
      final quality = (data.amountConfidence == ConfidenceLevel.high
              ? 8
              : data.totalAmount > 0
                  ? 4
                  : 0) +
          (data.rawMerchantName.isEmpty ? 0 : 2) +
          (data.dateConfidence == ConfidenceLevel.low ? 0 : 1);
      if (best.isEmpty || quality > score) {
        best = text;
        score = quality;
      }
      if (score >= 10) break;
    } catch (error) {
      // Only record the stage and type. Never log receipt text, paths or images.
      debugPrint('ReceiptOCR ${model.name} failed (${error.runtimeType})');
      continue;
    }
  }
  return best;
}
