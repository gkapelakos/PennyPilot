import 'package:flutter/material.dart';

const pine = Color(0xff103d32);
const citron = Color(0xffd0f582);
const apricot = Color(0xffffb087);

class PilotWordmark extends StatelessWidget {
  const PilotWordmark({super.key});

  @override
  Widget build(BuildContext context) =>
      Row(mainAxisSize: MainAxisSize.min, children: [
        const CustomPaint(size: Size.square(32), painter: _Mark()),
        const SizedBox(width: 8),
        Flexible(
            child: Text('PennyPilot',
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: Theme.of(context)
                    .textTheme
                    .titleLarge
                    ?.copyWith(letterSpacing: -1))),
      ]);
}

class _Mark extends CustomPainter {
  const _Mark();
  @override
  void paint(Canvas canvas, Size size) {
    canvas.drawCircle(const Offset(16, 16), 16, Paint()..color = citron);
    canvas.drawPath(
        Path()
          ..moveTo(5, 15)
          ..lineTo(25, 7)
          ..lineTo(19, 25)
          ..lineTo(14, 18)
          ..lineTo(21, 11)
          ..lineTo(12, 17)
          ..close(),
        Paint()..color = pine);
  }

  @override
  bool shouldRepaint(_Mark oldDelegate) => false;
}

/// A folded paper plane and its trail, drawn locally at the display resolution.
class FlightPath extends CustomPainter {
  const FlightPath();

  @override
  void paint(Canvas canvas, Size size) {
    canvas.scale(size.width / 340, size.height / 200);
    final brush = Paint();
    void fill(Path path, Color color) =>
        canvas.drawPath(path, brush..color = color);
    canvas.drawRect(const Rect.fromLTWH(0, 0, 340, 200),
        brush..color = const Color(0xffd8efdf));
    canvas.drawCircle(
        const Offset(253, 67), 40, brush..color = const Color(0xffffad6c));
    fill(
        Path()
          ..moveTo(0, 115)
          ..cubicTo(98, 39, 143, 199, 340, 86)
          ..lineTo(340, 200)
          ..lineTo(0, 200)
          ..close(),
        const Color(0xff95c9a7));
    fill(
        Path()
          ..moveTo(0, 175)
          ..cubicTo(144, 178, 222, 70, 340, 129)
          ..lineTo(340, 200)
          ..lineTo(0, 200)
          ..close(),
        const Color(0xff44866d));
    fill(
        Path()
          ..moveTo(0, 127)
          ..cubicTo(116, 109, 159, 209, 340, 151)
          ..lineTo(340, 200)
          ..lineTo(0, 200)
          ..close(),
        pine);
    final trail = Path()
      ..moveTo(-5, 148)
      ..cubicTo(86, 189, 111, 70, 66, 92)
      ..cubicTo(20, 114, 106, 161, 171, 91);
    final pen = Paint()
      ..style = PaintingStyle.stroke
      ..strokeCap = StrokeCap.round
      ..strokeWidth = 2
      ..color = Colors.white;
    for (final metric in trail.computeMetrics()) {
      for (double d = 0; d < metric.length; d += 9) {
        canvas.drawPath(metric.extractPath(d, d + 3.5), pen);
      }
    }
    const tip = Offset(246, 30);
    void fold(Offset a, Offset b, Color color) {
      final face = Path()
        ..moveTo(tip.dx, tip.dy)
        ..lineTo(a.dx, a.dy)
        ..lineTo(b.dx, b.dy)
        ..close();
      fill(face, color);
      canvas.drawPath(
          face,
          pen
            ..color = pine
            ..strokeJoin = StrokeJoin.round);
    }

    fold(const Offset(123, 62), const Offset(169, 80), Colors.white);
    fold(
        const Offset(169, 80), const Offset(173, 112), const Color(0xff73ab87));
    fold(const Offset(173, 112), const Offset(189, 90), pine);
    fold(const Offset(176, 85), const Offset(215, 118), citron);
    for (final center in [
      const Offset(91, 44),
      const Offset(288, 112),
      const Offset(51, 63)
    ]) {
      canvas.drawLine(center - const Offset(4, 0), center + const Offset(4, 0),
          pen..color = Colors.white);
      canvas.drawLine(
          center - const Offset(0, 4), center + const Offset(0, 4), pen);
    }
  }

  @override
  bool shouldRepaint(FlightPath oldDelegate) => false;
}
