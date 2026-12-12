import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';

import '../../core/burst_style.dart';

/// Original pixel feedback, confined to the upper panel and repainted in isolation.
class PixelBurst extends StatefulWidget {
  const PixelBurst({
    super.key,
    required this.label,
    required this.income,
    required this.reducedMotion,
    this.onCompleted,
    this.amount = 0,
  });
  final int amount;
  BurstStyle get style => burstStyleForMinor(amount);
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
        duration: Duration(
          milliseconds: widget.reducedMotion
              ? 180
              : burstDurationMillis(widget.style),
        ),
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
    if (oldWidget.amount != widget.amount ||
        oldWidget.label != widget.label ||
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
      style: widget.style,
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
    required this.style,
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
  final BurstStyle style;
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

  double _phase(double t, double start, double end) =>
      ((t - start) / (end - start)).clamp(0.0, 1.0);

  void _shockwave(Canvas canvas, Offset center, double t, double hit) {
    if (t < hit) return;
    final wave = Curves.easeOutCubic.transform(
      _phase(t, hit, math.min(1.0, hit + .45)),
    );
    _accentPaint.color = accent.withValues(alpha: (1 - wave) * .9);
    final reach = 30 + wave * 42;
    for (final x in [-1.0, 1.0]) {
      for (final y in [-1.0, 1.0]) {
        final point = center + Offset(x * reach, y * reach * .55);
        canvas.drawRect(
          Rect.fromLTWH(
            point.dx - (x > 0 ? 12 : 0),
            point.dy - (y > 0 ? 4 : 0),
            12,
            4,
          ),
          _accentPaint,
        );
        canvas.drawRect(
          Rect.fromLTWH(
            point.dx - (x > 0 ? 4 : 0),
            point.dy - (y > 0 ? 12 : 0),
            4,
            12,
          ),
          _accentPaint,
        );
      }
    }
  }

  void _sign(Canvas canvas, Offset point, double size) {
    canvas.drawRect(
      Rect.fromCenter(center: point, width: size, height: size * .23),
      _primaryPaint,
    );
    if (income) {
      canvas.drawRect(
        Rect.fromCenter(center: point, width: size * .23, height: size),
        _primaryPaint,
      );
    }
  }

  void _pixelPunch(Canvas canvas, Offset center, double t) {
    final arrive = Curves.easeOutCubic.transform(_phase(t, 0, .25));
    final rebound = math.sin(_phase(t, .25, .65) * math.pi);
    final point =
        center +
        Offset(
          0,
          (income ? 48 : -60) * (1 - arrive) - rebound * (income ? 18 : 8),
        );
    final squash = 1 - .25 * math.sin(_phase(t, .18, .4) * math.pi);
    canvas.save();
    canvas.translate(point.dx, point.dy);
    canvas.scale(1 / squash, squash);
    _sign(canvas, Offset.zero, 54);
    canvas.restore();
    _shockwave(canvas, center, t, .22);
    if (t > .22 && t < .8) {
      final spread = Curves.easeOutCubic.transform(_phase(t, .22, .8));
      _accentPaint.color = accent.withValues(alpha: 1 - spread);
      for (var i = 0; i < _directions.length; i += 3) {
        final point = center + _directions[i] * (36 + 42 * spread);
        canvas.drawRect(
          Rect.fromCenter(center: point, width: 8, height: 4),
          _accentPaint,
        );
      }
    }
  }

  @override
  void paint(Canvas canvas, Size size) {
    final t = progress.value;
    if (t >= 1 || size.isEmpty) return;
    final center = size.center(Offset.zero);
    if (!reducedMotion) {
      final fade = (1 - _phase(t, .78, 1));
      _primaryPaint.color = color.withValues(alpha: fade);
      _accentPaint.color = accent.withValues(alpha: fade * .85);
      // Keep all concepts within the central band even on short/narrow panels.
      final scale = math.min(
        1.0,
        math.min(size.width / 300, size.height / 320),
      );
      canvas.save();
      canvas.translate(center.dx, center.dy);
      canvas.scale(scale, scale);
      _pixelPunch(canvas, Offset.zero, t);
      canvas.restore();
      text.paint(canvas, center + Offset(-text.width / 2, 52 * scale));
    } else {
      text.paint(canvas, center - Offset(text.width / 2, text.height / 2));
    }
  }

  @override
  bool shouldRepaint(_SavePixels oldDelegate) =>
      oldDelegate.style != style ||
      oldDelegate.income != income ||
      oldDelegate.reducedMotion != reducedMotion ||
      oldDelegate.color != color ||
      oldDelegate.accent != accent ||
      oldDelegate.label != label;
}
