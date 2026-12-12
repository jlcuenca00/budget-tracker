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
      )..addStatusListener((status) {
        if (status == AnimationStatus.completed && mounted) {
          _painter?.text.dispose();
          _painter = null;
          setState(() => _finished = true);
          widget.onCompleted?.call();
        }
      });
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) _controller.forward();
    });
  }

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
             fontSize: 22,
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
  final _primaryPaint = Paint();
  final _accentPaint = Paint();
  static final _directions = List<Offset>.generate(12, (i) {
    final angle = i * math.pi * 2 / 12;
    return Offset(math.cos(angle), math.sin(angle));
  });

  @override
  void paint(Canvas canvas, Size size) {
    final t = progress.value;
    if (t >= 1 || size.isEmpty) return;
    final center = size.center(Offset.zero);
    if (!reducedMotion) {
      final gather = Curves.easeOutCubic.transform((t / 0.3).clamp(0.0, 1.0));
      final pop = Curves.easeOutCubic.transform(
        ((t - 0.3) / 0.7).clamp(0.0, 1.0),
      );
      final disperse = Curves.easeOutCubic.transform(t);
      final fade = (1 - ((t - 0.55) / 0.45)).clamp(0.0, 1.0);
      final radius = math.min(
        math.min(size.width * 0.31, size.height * 0.25),
        100.0,
      );
      _primaryPaint.color = color.withValues(alpha: fade);
      _accentPaint.color = accent.withValues(alpha: fade * 0.8);
      for (var i = 0; i < _directions.length; i++) {
        final direction = _directions[i];
        final spread = radius * (0.72 + (i % 3) * 0.12);
        final distance = income
            ? spread * (1 - gather) + 12 * gather + spread * 0.55 * pop
            : 12 + spread * disperse;
        final drift = income ? -36 * pop : 34 * t * t;
        final point =
            center +
            Offset(
              direction.dx * distance,
              direction.dy * distance * 0.72 + drift,
            );
        final block = i.isEven ? 8.0 : 6.0;
        final paint = i.isEven ? _primaryPaint : _accentPaint;
        final x = (point.dx / 2).round() * 2.0;
        final y = (point.dy / 2).round() * 2.0;
        // A fixed set of chunky stepped fragments, not a shower that scales
        // with transaction size. No random generation or text layout per frame.
        canvas.drawRect(Rect.fromLTWH(x, y, block * 2, block), paint);
        canvas.drawRect(Rect.fromLTWH(x, y + block, block, block), paint);
      }
      final impact = income ? (1 - pop) * gather : (1 - disperse);
      if (impact > 0.02) {
        final reach = 18 + 14 * (1 - impact);
        _accentPaint.color = color.withValues(alpha: impact * 0.8);
        for (final sign in [-1.0, 1.0]) {
          canvas.drawRect(
            Rect.fromCenter(
              center: center + Offset(sign * reach, 0),
              width: 12,
              height: 4,
            ),
            _accentPaint,
          );
          canvas.drawRect(
            Rect.fromCenter(
              center: center + Offset(0, sign * reach),
              width: 4,
              height: 12,
            ),
            _accentPaint,
          );
        }
      }
    }
    // Keep the acknowledged amount fixed at the same central anchor.
    text.paint(canvas, center - Offset(text.width / 2, text.height / 2));
  }

  @override
  bool shouldRepaint(_SavePixels oldDelegate) =>
      oldDelegate.income != income ||
      oldDelegate.reducedMotion != reducedMotion ||
      oldDelegate.color != color ||
      oldDelegate.accent != accent ||
      oldDelegate.label != label;
}
