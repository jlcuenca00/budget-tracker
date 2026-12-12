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

  void _coin(Canvas canvas, Offset center, double unit, {double flip = 1}) {
    canvas.save();
    canvas.translate(center.dx, center.dy);
    canvas.scale(flip, 1);
    const widths = [3, 5, 7, 7, 7, 5, 3];
    for (var row = 0; row < widths.length; row++) {
      canvas.drawRect(
        Rect.fromLTWH(
          -widths[row] * unit / 2,
          (row - 3.5) * unit,
          widths[row] * unit,
          unit,
        ),
        _primaryPaint,
      );
    }
    canvas.drawRect(
      Rect.fromCenter(center: Offset.zero, width: unit * 3, height: unit),
      _accentPaint,
    );
    if (income)
      canvas.drawRect(
        Rect.fromCenter(center: Offset.zero, width: unit, height: unit * 3),
        _accentPaint,
      );
    canvas.drawRect(
      Rect.fromLTWH(-unit * 2, -unit * 2.5, unit * 2, unit * .5),
      _accentPaint,
    );
    canvas.restore();
  }

  void _fragments(Canvas canvas, Offset center, double spread, double drift) {
    for (var i = 0; i < _directions.length; i++) {
      final point =
          center +
          Offset(
            _directions[i].dx * spread,
            _directions[i].dy * spread * .72 + drift,
          );
      final block = i.isEven ? 7.0 : 5.0;
      final paint = i.isEven ? _primaryPaint : _accentPaint;
      canvas.drawRect(
        Rect.fromLTWH(point.dx, point.dy, block * 2, block),
        paint,
      );
      canvas.drawRect(
        Rect.fromLTWH(point.dx, point.dy + block, block, block),
        paint,
      );
    }
  }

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

  void _slotFusion(Canvas canvas, Offset center, double t, int variant) {
    // All variants share one flipping coin and the same slot geometry.
    final start = variant == 2 || variant == 5 ? .12 : 0.0;
    final end = switch (variant) {
      3 => .38,
      2 => .53,
      5 => .48,
      _ => .44,
    };
    final flight = _phase(t, start, end);
    final travel = variant == 1
        ? Curves.easeInCubic.transform(flight)
        : Curves.fastOutSlowIn.transform(flight);
    var y = -55 + 110 * travel;
    var hit = variant == 3
        ? .23
        : variant == 2
        ? .37
        : variant == 5
        ? .34
        : .35;
    if (variant == 4) {
      // One coin contacts the rim, rebounds, then seats. Never a second save.
      if (t < .22) {
        y = -55 + 52 * Curves.easeOutCubic.transform(_phase(t, 0, .22));
      } else if (t < .36) {
        y = -3 - 23 * math.sin(_phase(t, .22, .36) * math.pi / 2);
      } else {
        y = -26 + 81 * Curves.easeInCubic.transform(_phase(t, .36, .58));
      }
      hit = .22;
    }
    if (income) y = -y;
    final impact = math.sin(_phase(t, hit, hit + .18) * math.pi);
    final flip = math
        .cos(flight * math.pi * (variant == 3 ? 3 : 2))
        .abs()
        .clamp(.18, 1.0);

    if (variant == 5 && t < .3) {
      final gather = Curves.easeOutCubic.transform(_phase(t, 0, .24));
      _fragments(canvas, center + const Offset(0, -36), 52 * (1 - gather), 0);
    }
    canvas.save();
    canvas.clipRect(
      Rect.fromLTRB(
        center.dx - 72,
        center.dy - 94,
        center.dx + 72,
        center.dy + 18,
      ),
    );
    var showCoin = true;
    if (variant == 2 && !income && t < .14) showCoin = false;
    if (showCoin) {
      canvas.save();
      canvas.translate(center.dx, center.dy + y);
      canvas.scale(1 + .1 * impact, 1 - .15 * impact);
      _coin(canvas, Offset.zero, 6, flip: flip);
      canvas.restore();
    }
    canvas.restore();

    // The slot compresses briefly on impact instead of waiting for a long fall.
    final slotWidth = 80 + (variant == 1 || variant == 2 ? 10 : 4) * impact;
    canvas.drawRect(
      Rect.fromCenter(
        center: center + const Offset(0, 22),
        width: slotWidth,
        height: 8 - 2 * impact,
      ),
      _primaryPaint,
    );
    canvas.drawRect(
      Rect.fromCenter(
        center: center + const Offset(0, 28),
        width: slotWidth - 12,
        height: 4,
      ),
      _accentPaint,
    );
    _shockwave(canvas, center + const Offset(0, 18), t, hit);
    if (variant == 4) _shockwave(canvas, center + const Offset(0, 18), t, .52);
    if (variant == 2) {
      final reveal = income ? _phase(t, .42, .68) : 1 - _phase(t, .1, .24);
      if (reveal > 0) {
        final offset = income
            ? -54 - 10 * math.sin(_phase(t, .42, .85) * math.pi)
            : -64 + 24 * _phase(t, 0, .14);
        _primaryPaint.color = color.withValues(
          alpha: reveal * (1 - _phase(t, .78, 1)),
        );
        _sign(canvas, center + Offset(0, offset), 34 * reveal);
      }
    }
    if (variant == 3 && t > .25 && t < .65) {
      final spark = math.sin(_phase(t, .25, .65) * math.pi);
      _accentPaint.color = accent.withValues(alpha: spark);
      for (final sign in [-1.0, 1.0]) {
        canvas.drawRect(
          Rect.fromCenter(
            center: center + Offset(sign * 48, 14 - spark * 12),
            width: 4,
            height: 12,
          ),
          _accentPaint,
        );
      }
    }
  }

  @override
  void paint(Canvas canvas, Size size) {
    final t = progress.value;
    if (t >= 1 || size.isEmpty) return;
    if (style == BurstStyle.chunky) {
      _paintChunky(canvas, size);
      return;
    }
    final center = size.center(Offset.zero);
    if (!reducedMotion) {
      final fade = (1 - _phase(t, .78, 1));
      _primaryPaint.color = color.withValues(alpha: fade);
      _accentPaint.color = accent.withValues(alpha: fade * .85);
      // Keep all concepts within the central band even on short/narrow panels.
      final scale = math.min(
        1.0,
        math.min(size.width / 300, size.height / 280),
      );
      canvas.save();
      canvas.translate(center.dx, center.dy);
      canvas.scale(scale, scale);
      switch (style) {
        case BurstStyle.slotSlam:
          _slotFusion(canvas, Offset.zero, t, 1);
          break;
        case BurstStyle.punchMint:
          _slotFusion(canvas, Offset.zero, t, 2);
          break;
        case BurstStyle.snapFlip:
          _slotFusion(canvas, Offset.zero, t, 3);
          break;
        case BurstStyle.doubleTapSlot:
          _slotFusion(canvas, Offset.zero, t, 4);
          break;
        case BurstStyle.magnetPunch:
          _slotFusion(canvas, Offset.zero, t, 5);
          break;
        case BurstStyle.chunky:
          break;
      }
      canvas.restore();
      text.paint(canvas, center + Offset(-text.width / 2, 52 * scale));
    } else {
      text.paint(canvas, center - Offset(text.width / 2, text.height / 2));
    }
  }

  void _paintChunky(Canvas canvas, Size size) {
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
      oldDelegate.style != style ||
      oldDelegate.income != income ||
      oldDelegate.reducedMotion != reducedMotion ||
      oldDelegate.color != color ||
      oldDelegate.accent != accent ||
      oldDelegate.label != label;
}
