import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';

/// Original pixel feedback, confined to the upper panel and repainted in isolation.
class PixelBurst extends StatefulWidget {
  const PixelBurst({
    super.key,
    required this.label,
    required this.income,
    required this.reducedMotion,
    this.onCompleted,
  });
  final String label;
  final bool income;
  final bool reducedMotion;
  final VoidCallback? onCompleted;

  @override
  State<PixelBurst> createState() => _PixelBurstState();
}

class _PixelBurstState extends State<PixelBurst>
    with SingleTickerProviderStateMixin {
  late final _controller =
      AnimationController(
          vsync: this,
          duration: Duration(milliseconds: widget.reducedMotion ? 180 : 420),
        )
        ..addStatusListener((status) {
          if (status == AnimationStatus.completed && mounted) {
            _painter?.text.dispose();
            _painter = null;
            setState(() => _finished = true);
            widget.onCompleted?.call();
          }
        })
        ..forward();
  _SavePixels? _painter;
  bool _finished = false;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _configurePainter();
  }

  @override
  void didUpdateWidget(PixelBurst oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.label != widget.label ||
        oldWidget.income != widget.income ||
        oldWidget.reducedMotion != widget.reducedMotion) {
      _configurePainter();
    }
  }

  void _configurePainter() {
    if (_finished) return;
    _painter?.text.dispose();
    _painter = _SavePixels(
      progress: _controller,
      label: widget.label,
      income: widget.income,
      reducedMotion:
          widget.reducedMotion || MediaQuery.disableAnimationsOf(context),
      color: Theme.of(context).colorScheme.primary,
      accent: Theme.of(context).colorScheme.secondary,
      direction: Directionality.of(context),
      fontFamily: Theme.of(context).textTheme.bodyMedium?.fontFamily,
    );
  }

  @override
  void dispose() {
    _painter?.text.dispose();
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    if (_finished) return const SizedBox.shrink();
    return IgnorePointer(
      child: ExcludeSemantics(
        child: RepaintBoundary(
          child: CustomPaint(painter: _painter, child: const SizedBox.expand()),
        ),
      ),
    );
  }
}

class _SavePixels extends CustomPainter {
  _SavePixels({
    required this.progress,
    required this.label,
    required this.income,
    required this.reducedMotion,
    required this.color,
    required this.accent,
    required TextDirection direction,
    required String? fontFamily,
  }) : text = TextPainter(
         text: TextSpan(
           text: label,
           style: TextStyle(
             color: color,
             fontSize: 24,
             fontFamily: fontFamily,
             fontWeight: FontWeight.w800,
           ),
         ),
         textDirection: direction,
         maxLines: 1,
       )..layout(),
       super(repaint: progress);

  final Animation<double> progress;
  final String label;
  final bool income;
  final bool reducedMotion;
  final Color color;
  final Color accent;
  final TextPainter text;
  static final _directions = List<Offset>.generate(16, (i) {
    final angle = i * math.pi * 2 / 16;
    return Offset(math.cos(angle), math.sin(angle));
  });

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
      final primaryPaint = Paint()..color = color.withValues(alpha: fade);
      final accentPaint = Paint()..color = accent.withValues(alpha: fade);
      for (var i = 0; i < 16; i++) {
        final direction = _directions[i];
        final distance = (28 + radius * (0.65 + (i % 3) * 0.12)) * travel;
        final point =
            center +
            Offset(
              direction.dx * distance,
              direction.dy * distance * 0.65 + (income ? -42 : 20) * t * t,
            );
        final block = i.isEven ? 8.0 : 5.0;
        final paint = i.isEven ? primaryPaint : accentPaint;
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
        : Curves.easeOutCubic.transform((t / 0.35).clamp(0.0, 1.0));
    final scale = reducedMotion ? 1.0 : 0.9 + 0.1 * pop;
    final y =
        center.dy - (reducedMotion ? 0 : 24 * Curves.easeOutCubic.transform(t));
    canvas.save();
    canvas.translate(center.dx, y);
    canvas.scale(scale);
    text.paint(canvas, Offset(-text.width / 2, -text.height / 2));
    canvas.restore();
  }

  @override
  bool shouldRepaint(_SavePixels oldDelegate) =>
      oldDelegate.income != income ||
      oldDelegate.reducedMotion != reducedMotion ||
      oldDelegate.color != color ||
      oldDelegate.accent != accent ||
      oldDelegate.label != label;
}
