import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';

/// Original procedural coin/spark artwork; rendered only after a durable save.
class PixelBurst extends StatefulWidget {
  const PixelBurst({
    super.key,
    required this.label,
    required this.income,
    required this.reducedMotion,
  });
  final String label;
  final bool income;
  final bool reducedMotion;
  @override
  State<PixelBurst> createState() => _PixelBurstState();
}

class _PixelBurstState extends State<PixelBurst>
    with SingleTickerProviderStateMixin {
  late final _controller = AnimationController(
    vsync: this,
    duration: Duration(milliseconds: widget.reducedMotion ? 180 : 750),
  )..forward();
  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => IgnorePointer(
    child: ExcludeSemantics(
      child: AnimatedBuilder(
        animation: _controller,
        builder: (_, _) {
          final t = _controller.value;
          if (t == 1) return const SizedBox.shrink();
          return Opacity(
            opacity: 1 - t,
            child: Stack(
              alignment: Alignment.center,
              children: [
                if (!widget.reducedMotion)
                  Positioned.fill(
                    child: CustomPaint(painter: _Pixels(t, widget.income)),
                  ),
                Transform.translate(
                  offset: Offset(0, widget.reducedMotion ? 0 : -70 * t),
                  child: Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 16,
                      vertical: 10,
                    ),
                    decoration: BoxDecoration(
                      color: Theme.of(context).colorScheme.inverseSurface,
                      borderRadius: BorderRadius.circular(12),
                    ),
                    child: Text(
                      widget.label,
                      style: TextStyle(
                        fontSize: 24,
                        fontWeight: FontWeight.w800,
                        color: Theme.of(context).colorScheme.onInverseSurface,
                      ),
                    ),
                  ),
                ),
              ],
            ),
          );
        },
      ),
    ),
  );
}

class _Pixels extends CustomPainter {
  _Pixels(this.t, this.income);
  final double t;
  final bool income;
  @override
  void paint(Canvas canvas, Size size) {
    final center = Offset(size.width / 2, size.height / 2);
    for (var i = 0; i < 24; i++) {
      final angle = i * math.pi * 2 / 24;
      final travel = (45 + (i % 5) * 15) * Curves.easeOut.transform(t);
      final point =
          center +
          Offset(
            math.cos(angle) * travel,
            math.sin(angle) * travel + (income ? -35 : 55) * t * t,
          );
      final paint = Paint()
        ..color = [
          const Color(0xFFFFC95C),
          const Color(0xFFFF9C75),
          const Color(0xFFA9DDB1),
          const Color(0xFFB5B2FF),
        ][i % 4];
      final block = i.isEven ? 5.0 : 3.0;
      // Positions snap to a small grid to retain a pixel-art finish.
      final x = (point.dx / 2).round() * 2.0;
      final y = (point.dy / 2).round() * 2.0;
      canvas.drawRect(Rect.fromLTWH(x, y, block * 2, block * 2), paint);
      if (i % 4 == 0) {
        canvas.drawRect(
          Rect.fromLTWH(x + block, y - block, block, block * 4),
          paint,
        );
      }
    }
  }

  @override
  bool shouldRepaint(_Pixels oldDelegate) =>
      oldDelegate.t != t || oldDelegate.income != income;
}
