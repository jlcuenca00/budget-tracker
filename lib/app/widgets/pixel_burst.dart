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
              : widget.style == BurstStyle.chunky
              ? 420
              : 660,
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

  void _coinShatter(Canvas canvas, Offset center, double t) {
    final phase = income ? 1 - t : t;
    if (phase < .35) {
      final appear = income
          ? 1 + .12 * math.sin(_phase(t, .65, 1) * math.pi)
          : Curves.easeOutBack.transform(_phase(t, 0, .18));
      _coin(canvas, center, 6 * appear);
      if (!income && phase > .20) {
        // A stepped crack marks impact before the coin separates.
        for (var i = 0; i < 4; i++) {
          canvas.drawRect(
            Rect.fromLTWH(
              center.dx + (i.isEven ? -2 : 2),
              center.dy - 18 + i * 9,
              4,
              10,
            ),
            _accentPaint,
          );
        }
      }
    } else {
      final split = Curves.easeOutCubic.transform(_phase(phase, .35, 1));
      _fragments(canvas, center, 8 + split * 76, 28 * split * split);
    }
  }

  void _stamp(Canvas canvas, Offset center, double t) {
    final down = Curves.easeOutCubic.transform(_phase(t, 0, .26));
    final rebound = _phase(t, .26, .72);
    final y =
        (income ? 52 : -60) * (1 - down) -
        math.sin(rebound * math.pi) * (income ? 22 : 10);
    final squash = 1 - .28 * math.sin(_phase(t, .18, .42) * math.pi);
    canvas.save();
    canvas.translate(center.dx, center.dy + y);
    canvas.scale(1 / squash, squash);
    canvas.drawRect(const Rect.fromLTWH(-26, -7, 52, 14), _primaryPaint);
    if (income)
      canvas.drawRect(const Rect.fromLTWH(-7, -26, 14, 52), _primaryPaint);
    canvas.restore();
    if (t > .24) {
      final wave = Curves.easeOutCubic.transform(_phase(t, .24, 1));
      _accentPaint.color = accent.withValues(alpha: (1 - wave) * .9);
      final reach = 26 + wave * 62;
      // Four detached corners make a square pixel shockwave.
      for (final x in [-1.0, 1.0]) {
        for (final y in [-1.0, 1.0]) {
          final point = center + Offset(x * reach, y * reach * .64);
          canvas.drawRect(
            Rect.fromLTWH(point.dx, point.dy, 12, 4),
            _accentPaint,
          );
          canvas.drawRect(
            Rect.fromLTWH(point.dx, point.dy, 4, 12),
            _accentPaint,
          );
        }
      }
    }
  }

  void _portal(Canvas canvas, Offset center, double t) {
    final opening = math.sin(math.pi * t).clamp(0.0, 1.0);
    final angle = t * math.pi * 2;
    final cosine = math.cos(angle), sine = math.sin(angle);
    final radius = 14 + 24 * opening;
    for (var i = 0; i < _directions.length; i++) {
      final d = _directions[i];
      final point =
          center +
          Offset(
            (d.dx * cosine - d.dy * sine) * radius,
            (d.dx * sine + d.dy * cosine) * radius * .5,
          );
      canvas.drawRect(
        Rect.fromCenter(center: point, width: 7, height: 5),
        i.isEven ? _primaryPaint : _accentPaint,
      );
    }
    final travel = Curves.easeInOutCubic.transform(_phase(t, .08, .88));
    final visible = income ? travel : 1 - travel;
    final coinCenter = center + Offset(0, -54 * visible);
    for (var i = 1; i <= 4; i++) {
      final trail = center + Offset(0, -54 * visible * (1 - i / 5));
      canvas.drawRect(
        Rect.fromCenter(center: trail, width: 4, height: 4),
        _accentPaint,
      );
    }
    if (visible > .02) _coin(canvas, coinCenter, 5 * visible);
  }

  void _slot(Canvas canvas, Offset center, double t) {
    final travel = Curves.easeInOutCubic.transform(t);
    final y = income ? 55 - 110 * travel : -55 + 110 * travel;
    final flip = math.cos(t * math.pi * 2).abs().clamp(.16, 1.0);
    // Clip the coin at the slot mouth, not the entire effect.
    canvas.save();
    canvas.clipRect(
      Rect.fromLTRB(
        center.dx - 64,
        center.dy - 90,
        center.dx + 64,
        center.dy + 18,
      ),
    );
    _coin(canvas, center + Offset(0, y), 6, flip: flip);
    canvas.restore();
    canvas.drawRect(
      Rect.fromLTWH(center.dx - 40, center.dy + 18, 80, 8),
      _primaryPaint,
    );
    canvas.drawRect(
      Rect.fromLTWH(center.dx - 34, center.dy + 26, 68, 4),
      _accentPaint,
    );
    if (t > .35 && t < .8) {
      final pulse = math.sin(_phase(t, .35, .8) * math.pi);
      _accentPaint.color = accent.withValues(alpha: pulse);
      for (final sign in [-1.0, 1.0]) {
        canvas.drawRect(
          Rect.fromLTWH(
            center.dx + sign * (44 + 12 * pulse),
            center.dy + 12,
            4,
            12,
          ),
          _accentPaint,
        );
      }
    }
  }

  void _blocks(Canvas canvas, Offset center, double t) {
    final snap = Curves.easeOutCubic.transform(_phase(t, .28, 1));
    final bounce = math.sin(_phase(t, .65, 1) * math.pi) * 12;
    for (var row = 0; row < 3; row++) {
      for (var col = 0; col < 3; col++) {
        final index = row * 3 + col;
        final local = _phase(t, index * .065, index * .065 + .18);
        if (income && local == 0) continue;
        final x = (col - 1) * 16.0 + (income ? 0 : (col - 1) * 60 * snap);
        final y =
            (row - 1) * 16.0 +
            (income
                ? -38 * (1 - Curves.easeOutCubic.transform(local)) - bounce
                : 40 * snap * snap + (row - 1) * 26 * snap);
        final stretch = income
            ? 1.0
            : 1 + .22 * math.sin(_phase(t, 0, .28) * math.pi);
        canvas.drawRect(
          Rect.fromCenter(
            center: center + Offset(x * stretch, y),
            width: 13 * stretch,
            height: 13 / stretch,
          ),
          index.isEven ? _primaryPaint : _accentPaint,
        );
      }
    }
    if (income && t > .7)
      _fragments(
        canvas,
        center,
        28 + 32 * _phase(t, .7, 1),
        -12 * _phase(t, .7, 1),
      );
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
        case BurstStyle.coinShatter:
          _coinShatter(canvas, Offset.zero, t);
          break;
        case BurstStyle.arcadeStamp:
          _stamp(canvas, Offset.zero, t);
          break;
        case BurstStyle.portal:
          _portal(canvas, Offset.zero, t);
          break;
        case BurstStyle.coinSlot:
          _slot(canvas, Offset.zero, t);
          break;
        case BurstStyle.blockTransform:
          _blocks(canvas, Offset.zero, t);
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
