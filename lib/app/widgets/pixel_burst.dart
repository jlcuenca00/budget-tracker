import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';

/// Original pixel feedback, confined to the save area and repainted in isolation.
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
    duration: Duration(milliseconds: widget.reducedMotion ? 220 : 680),
  )..forward();

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => IgnorePointer(
    child: ExcludeSemantics(
      child: RepaintBoundary(
        child: CustomPaint(
          painter: _SavePixels(
            progress: _controller,
            label: widget.label,
            income: widget.income,
            reducedMotion:
                widget.reducedMotion || MediaQuery.disableAnimationsOf(context),
            color: Theme.of(context).colorScheme.primary,
            accent: Theme.of(context).colorScheme.secondary,
            direction: Directionality.of(context),
          ),
          child: const SizedBox.expand(),
        ),
      ),
    ),
  );
}

class _SavePixels extends CustomPainter {
  _SavePixels({
    required this.progress,
    required String label,
    required this.income,
    required this.reducedMotion,
    required this.color,
    required this.accent,
    required TextDirection direction,
  }) : text = TextPainter(
         text: TextSpan(
           text: label,
           style: TextStyle(
             color: color,
             fontSize: 30,
             fontWeight: FontWeight.w800,
           ),
         ),
         textDirection: direction,
         maxLines: 1,
       )..layout(),
       super(repaint: progress);

  final Animation<double> progress;
  final bool income;
  final bool reducedMotion;
  final Color color;
  final Color accent;
  final TextPainter text;

  @override
  void paint(Canvas canvas, Size size) {
    final t = progress.value;
    if (t >= 1) {
      return;
    }
    final center = Offset(size.width / 2, size.height * 0.65);
    if (!reducedMotion) {
      final travel = income
          ? 1 - Curves.easeInCubic.transform(t)
          : Curves.easeOutCubic.transform(t);
      final fade = (1 - t).clamp(0.0, 1.0);
      final radius = math.min(size.width * 0.38, 130.0);
      for (var i = 0; i < 16; i++) {
        final angle = i * math.pi * 2 / 16;
        final distance = (28 + radius * (0.65 + (i % 3) * 0.12)) * travel;
        final point =
            center +
            Offset(
              math.cos(angle) * distance,
              math.sin(angle) * distance * 0.65 + (income ? -42 : 20) * t * t,
            );
        final block = i.isEven ? 8.0 : 5.0;
        final paint = Paint()
          ..color = (i.isEven ? color : accent).withValues(alpha: fade);
        final x = (point.dx / 2).round() * 2.0;
        final y = (point.dy / 2).round() * 2.0;
        canvas.drawRect(Rect.fromLTWH(x, y, block, block), paint);
        if (i % 4 == 0) {
          canvas.drawRect(
            Rect.fromLTWH(x - block, y + block, block * 3, block),
            paint,
          );
          canvas.drawRect(Rect.fromLTWH(x, y + block * 2, block, block), paint);
        }
      }
    }
    final pop = reducedMotion
        ? 1.0
        : Curves.easeOutBack.transform((t / 0.35).clamp(0.0, 1.0));
    final scale = reducedMotion ? 1.0 : 0.7 + 0.3 * pop;
    final y =
        center.dy - (reducedMotion ? 0 : 65 * Curves.easeOutCubic.transform(t));
    canvas.save();
    canvas.translate(center.dx, y);
    canvas.scale(scale);
    text.paint(canvas, Offset(-text.width / 2, -text.height / 2));
    canvas.restore();
  }

  @override
  bool shouldRepaint(_SavePixels oldDelegate) => true;
}
