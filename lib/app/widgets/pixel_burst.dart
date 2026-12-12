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

  static final _paper = Path()
    ..moveTo(-25, -34)
    ..lineTo(25, -34)
    ..lineTo(25, 34)
    ..lineTo(20, 39)
    ..lineTo(15, 34)
    ..lineTo(10, 39)
    ..lineTo(5, 34)
    ..lineTo(0, 39)
    ..lineTo(-5, 34)
    ..lineTo(-10, 39)
    ..lineTo(-15, 34)
    ..lineTo(-20, 39)
    ..lineTo(-25, 34)
    ..close();

  void _paperArtwork(Canvas canvas) {
    canvas.drawPath(_paper, _primaryPaint);
    canvas.drawRect(const Rect.fromLTWH(-15, -24, 30, 4), _accentPaint);
    canvas.drawRect(const Rect.fromLTWH(-15, -14, 21, 4), _accentPaint);
    if (income) {
      for (final point in const [
        Offset(-10, 6),
        Offset(-6, 10),
        Offset(-2, 6),
        Offset(2, 2),
        Offset(6, -2),
        Offset(10, -6),
      ]) {
        canvas.drawRect(
          Rect.fromLTWH(point.dx, point.dy + 10, 5, 5),
          _accentPaint,
        );
      }
    } else {
      canvas.drawRect(const Rect.fromLTWH(-15, 10, 25, 4), _accentPaint);
      canvas.drawRect(const Rect.fromLTWH(-15, 20, 16, 4), _accentPaint);
    }
  }

  void _receiptRip(Canvas canvas, Offset center, double t) {
    final rip = income
        ? 1 - Curves.easeOutCubic.transform(_phase(t, 0, .66))
        : Curves.easeInCubic.transform(_phase(t, .24, .9));
    final pop = income
        ? 1 + .08 * math.sin(_phase(t, .66, 1) * math.pi)
        : Curves.easeOutBack.transform(_phase(t, 0, .16));
    for (final side in [-1.0, 1.0]) {
      canvas.save();
      canvas.translate(
        center.dx + side * rip * 30,
        center.dy + side * rip * 24,
      );
      canvas.rotate(side * rip * .2);
      canvas.scale(pop, pop);
      canvas.clipRect(
        side < 0
            ? const Rect.fromLTRB(-40, -50, 40, 0)
            : const Rect.fromLTRB(-40, 0, 40, 50),
      );
      _paperArtwork(canvas);
      canvas.restore();
    }
    if (t > .2 && t < .8) {
      for (var i = 0; i < 6; i++) {
        final x = center.dx + (i - 2.5) * 13 * rip;
        final y = center.dy + (i.isEven ? -1 : 1) * rip * 30;
        canvas.drawRect(
          Rect.fromCenter(center: Offset(x, y), width: 4, height: 4),
          _accentPaint,
        );
      }
    }
  }

  void _energyBeam(Canvas canvas, Offset center, double t) {
    final flight = Curves.fastOutSlowIn.transform(_phase(t, 0, .78));
    final direction = income ? -1.0 : 1.0;
    final head = -78 + flight * 156;
    for (var i = 5; i >= 0; i--) {
      final tail = i / 6;
      _primaryPaint.color = color.withValues(
        alpha: (1 - tail) * (1 - _phase(t, .72, 1)),
      );
      final y = center.dy + direction * (head - i * 12);
      canvas.drawRect(
        Rect.fromCenter(
          center: Offset(center.dx, y),
          width: 10 - i.toDouble(),
          height: 23,
        ),
        _primaryPaint,
      );
      _accentPaint.color = accent.withValues(
        alpha: (1 - tail) * (1 - _phase(t, .72, 1)),
      );
      canvas.drawRect(
        Rect.fromCenter(center: Offset(center.dx, y), width: 3, height: 18),
        _accentPaint,
      );
    }
    if (t > .18 && t < .75) {
      final spread = Curves.easeOutCubic.transform(_phase(t, .18, .75));
      _accentPaint.color = accent.withValues(alpha: 1 - spread);
      for (final sign in [-1.0, 1.0]) {
        for (var i = 0; i < 3; i++) {
          canvas.drawRect(
            Rect.fromCenter(
              center: center + Offset(sign * (12 + spread * 36), (i - 1) * 17),
              width: 12,
              height: 4,
            ),
            _accentPaint,
          );
        }
      }
    }
  }

  void _inkStamp(Canvas canvas, Offset center, double t) {
    final fall = Curves.easeOutCubic.transform(_phase(t, 0, .24));
    final rebound = math.sin(_phase(t, .24, .65) * math.pi);
    final squeeze = 1 - .24 * math.sin(_phase(t, .16, .38) * math.pi);
    canvas.save();
    canvas.translate(
      center.dx,
      center.dy - 50 * (1 - fall) - (income ? 12 : 3) * rebound,
    );
    canvas.rotate((income ? 1 : -1) * .08 * (1 - rebound));
    canvas.scale(1 / squeeze, squeeze);
    // A rough rectangular ink impression, visually separate from the free punch.
    canvas.drawRect(const Rect.fromLTWH(-34, -27, 68, 5), _primaryPaint);
    canvas.drawRect(const Rect.fromLTWH(-34, 22, 68, 5), _primaryPaint);
    canvas.drawRect(const Rect.fromLTWH(-34, -22, 5, 44), _primaryPaint);
    canvas.drawRect(const Rect.fromLTWH(29, -22, 5, 44), _primaryPaint);
    _sign(canvas, Offset.zero, 34);
    canvas.restore();
    if (t > .2) {
      final splash = Curves.easeOutCubic.transform(_phase(t, .2, .72));
      _accentPaint.color = accent.withValues(alpha: (1 - splash) * .9);
      for (var i = 0; i < _directions.length; i++) {
        final point =
            center +
            Offset(
              _directions[i].dx * (38 + 20 * splash),
              _directions[i].dy * (30 + 22 * splash),
            );
        final block = i.isEven ? 7.0 : 4.0;
        canvas.drawRect(
          Rect.fromCenter(center: point, width: block, height: block),
          _accentPaint,
        );
      }
    }
  }

  void _tileFlip(Canvas canvas, Offset center, double t) {
    for (var row = 0; row < 3; row++) {
      for (var col = 0; col < 3; col++) {
        final diagonal = income ? 4 - row - col : row + col;
        final turn = _phase(t, diagonal * .065, diagonal * .065 + .43);
        final width = 18 * math.cos(turn * math.pi).abs().clamp(.06, 1.0);
        final front = turn < .5;
        final plus = row == 1 || col == 1;
        final intensity = income
            ? (front ? .25 : (plus ? 1.0 : .16))
            : (front ? 1.0 : .22);
        _primaryPaint.color = color.withValues(
          alpha: intensity * (1 - _phase(t, .78, 1)),
        );
        final point = center + Offset((col - 1) * 23.0, (row - 1) * 23.0);
        canvas.drawRect(
          Rect.fromCenter(center: point, width: width, height: 18),
          _primaryPaint,
        );
        if (width > 5) {
          canvas.drawRect(
            Rect.fromLTWH(point.dx - width / 2, point.dy - 9, width, 2),
            _accentPaint,
          );
        }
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
        math.min(size.width / 300, size.height / 320),
      );
      canvas.save();
      canvas.translate(center.dx, center.dy);
      canvas.scale(scale, scale);
      switch (style) {
        case BurstStyle.pixelPunch:
          _pixelPunch(canvas, Offset.zero, t);
          break;
        case BurstStyle.receiptRip:
          _receiptRip(canvas, Offset.zero, t);
          break;
        case BurstStyle.energyBeam:
          _energyBeam(canvas, Offset.zero, t);
          break;
        case BurstStyle.inkStamp:
          _inkStamp(canvas, Offset.zero, t);
          break;
        case BurstStyle.tileFlip:
          _tileFlip(canvas, Offset.zero, t);
          break;
        case BurstStyle.chunky:
          break;
      }
      canvas.restore();
      final labelY = style == BurstStyle.receiptRip ? 82.0 : 52.0;
      text.paint(canvas, center + Offset(-text.width / 2, labelY * scale));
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
