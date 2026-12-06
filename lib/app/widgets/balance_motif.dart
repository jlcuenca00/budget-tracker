import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';

/// An original, static paper rosette. Decoration carries no financial meaning.
class BalanceMotif extends StatelessWidget {
  const BalanceMotif({super.key});

  @override
  Widget build(BuildContext context) => ExcludeSemantics(
    child: CustomPaint(size: const Size.square(48), painter: _RosettePainter()),
  );
}

class _RosettePainter extends CustomPainter {
  @override
  void paint(Canvas canvas, Size size) {
    final center = size.center(Offset.zero);
    final path = Path();
    for (var i = 0; i <= 160; i++) {
      final angle = i * 2 * math.pi / 160;
      final radius = size.shortestSide * (0.42 + 0.06 * math.cos(10 * angle));
      final point = center + Offset(math.cos(angle), math.sin(angle)) * radius;
      if (i == 0) {
        path.moveTo(point.dx, point.dy);
      } else {
        path.lineTo(point.dx, point.dy);
      }
    }
    path.close();
    canvas.drawPath(path, Paint()..color = const Color(0xFFB9CF67));
    canvas.drawCircle(
      center,
      size.shortestSide * 0.11,
      Paint()..color = const Color(0xFF29241F),
    );
  }

  @override
  bool shouldRepaint(_RosettePainter oldDelegate) => false;
}
