import 'dart:math' as math;

import 'package:flutter/material.dart';

class WelcomeIllustration extends StatelessWidget {
  const WelcomeIllustration({super.key});

  @override
  Widget build(BuildContext context) =>
      const CustomPaint(painter: _WelcomeIllustrationPainter());
}

class _WelcomeIllustrationPainter extends CustomPainter {
  const _WelcomeIllustrationPainter();

  @override
  void paint(Canvas canvas, Size size) {
    final scale = math.min(size.width / 390, size.height / 524);
    final circles = Paint()..color = const Color(0xFF0E5551);

    canvas.save();
    canvas.clipRect(Offset.zero & size);
    canvas.drawCircle(Offset(39 * scale, 59 * scale), 71 * scale, circles);
    canvas.drawCircle(
      Offset(size.width - 57 * scale, 87 * scale),
      143 * scale,
      circles,
    );

    canvas.translate(
      (size.width - 390 * scale) / 2,
      (size.height - 524 * scale) * .35,
    );
    canvas.scale(scale);

    final route = Path()
      ..moveTo(-11, 310)
      ..cubicTo(83, 258, 145, 350, 228, 291)
      ..cubicTo(285, 249, 327, 228, 398, 262);
    final routePaint = Paint()
      ..color = const Color(0xFF13978B)
      ..strokeCap = StrokeCap.round
      ..strokeWidth = 9;

    final curve = route.computeMetrics().first;
    for (var distance = 0.0; distance < curve.length; distance += 24) {
      final dot = curve.getTangentForOffset(distance)!;
      canvas.drawLine(
        dot.position - dot.vector,
        dot.position + dot.vector,
        routePaint,
      );
    }

    final white = Paint()..color = Colors.white;
    final coral = Paint()..color = const Color(0xFFFF7D5F);
    final dark = Paint()..color = const Color(0xFF092D2F);
    canvas.drawCircle(const Offset(78, 282), 9, white);
    canvas.drawCircle(const Offset(78, 282), 4, dark);
    canvas.drawCircle(const Offset(300, 256), 9, coral);

    final van = RRect.fromRectAndRadius(
      const Rect.fromLTWH(148, 198, 120, 68),
      const Radius.circular(19),
    );
    canvas.drawRRect(van, coral);
    canvas.drawRect(
      const Rect.fromLTWH(148, 239, 120, 9),
      Paint()..color = const Color(0xFFE95F46),
    );

    final glass = Paint()..color = const Color(0xFFFFF6F1);
    for (final left in [160.0, 194.0, 228.0]) {
      canvas.drawRRect(
        RRect.fromRectAndRadius(
          Rect.fromLTWH(left, 210, 28, 20),
          const Radius.circular(5),
        ),
        glass,
      );
    }
    for (final wheel in [const Offset(176, 268), const Offset(240, 268)]) {
      canvas.drawCircle(wheel, 11, dark);
      canvas.drawCircle(wheel, 4, glass);
    }
    canvas.restore();
  }

  @override
  bool shouldRepaint(_WelcomeIllustrationPainter oldDelegate) => false;
}
