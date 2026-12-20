import 'package:flutter/material.dart';

class NovaSysBrand extends StatelessWidget {
  const NovaSysBrand({super.key, this.compact = false});

  final bool compact;

  @override
  Widget build(BuildContext context) => FittedBox(
    fit: BoxFit.scaleDown,
    child: Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        DecoratedBox(
          decoration: BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.circular(compact ? 13 : 16),
          ),
          child: SizedBox.square(
            dimension: compact ? 48 : 62,
            child: Center(
              child: CustomPaint(
                size: Size.square(compact ? 20 : 24),
                painter: const _NovaSysMark(),
              ),
            ),
          ),
        ),
        SizedBox(width: compact ? 12 : 14),
        Text(
          'NovaSys',
          style: Theme.of(context).textTheme.headlineLarge!.copyWith(
            color: Colors.white,
            fontSize: compact ? 24 : 34,
            fontWeight: FontWeight.w700,
            height: 1,
          ),
        ),
      ],
    ),
  );
}

class _NovaSysMark extends CustomPainter {
  const _NovaSysMark();

  @override
  void paint(Canvas canvas, Size size) {
    canvas.save();
    canvas.scale(size.width / 24);
    final letter = Path()
      ..moveTo(3, 21)
      ..lineTo(3, 3)
      ..lineTo(21, 21)
      ..lineTo(21, 5);
    final stroke = Paint()
      ..color = const Color(0xFF137A70)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 3
      ..strokeCap = StrokeCap.round
      ..strokeJoin = StrokeJoin.round;

    canvas.drawPath(letter, stroke);
    canvas.drawCircle(
      const Offset(21, 3),
      2,
      Paint()..color = const Color(0xFFF47D64),
    );
    canvas.restore();
  }

  @override
  bool shouldRepaint(_NovaSysMark oldDelegate) => false;
}
