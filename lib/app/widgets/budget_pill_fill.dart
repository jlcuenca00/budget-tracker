import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';

import '../../core/budget_fill.dart';

/// Background only: controller ticks repaint this surface, not pill text/layout.
class BudgetPillFill extends StatefulWidget {
  const BudgetPillFill({super.key, required this.values});
  final BudgetFillValues values;
  @override
  State<BudgetPillFill> createState() => _BudgetPillFillState();
}

class _BudgetPillFillState extends State<BudgetPillFill>
    with TickerProviderStateMixin {
  late final _saved = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 250),
    value: 1,
  );
  late final _preview = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 300),
    value: 1,
  );
  late final _wave = AnimationController(
    vsync: this,
    duration: const Duration(seconds: 4),
  );
  late double _savedFrom = widget.values.saved, _savedTo = widget.values.saved;
  late double _previewFrom = widget.values.preview,
      _previewTo = widget.values.preview;
  late double _markerFrom = widget.values.hasDraft ? 1 : 0,
      _markerTo = _markerFrom;
  bool _quiet = false;
  final _geometry = _MarkerGeometry();
  double get _savedValue =>
      _savedFrom +
      (_savedTo - _savedFrom) * Curves.easeOutCubic.transform(_saved.value);
  double get _previewValue =>
      _previewFrom +
      (_previewTo - _previewFrom) *
          Curves.easeOutCubic.transform(_preview.value);
  double get _marker =>
      _markerFrom + (_markerTo - _markerFrom) * _preview.value;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _quiet = MediaQuery.disableAnimationsOf(context);
    if (_quiet) {
      _saved.value = 1;
      _preview.value = 1;
    }
    _syncWave();
  }

  void _syncWave() {
    final moving =
        !_quiet &&
        TickerMode.valuesOf(context).enabled &&
        (_previewTo > 0 && _previewTo < 1 ||
            _markerTo > 0 ||
            _preview.isAnimating ||
            _saved.isAnimating);
    if (moving && !_wave.isAnimating) _wave.repeat();
    if (!moving) _wave.stop();
  }

  @override
  void initState() {
    super.initState();
    _preview.addStatusListener((_) {
      if (mounted) _syncWave();
    });
    _saved.addStatusListener((_) {
      if (mounted) _syncWave();
    });
  }

  @override
  void didUpdateWidget(BudgetPillFill oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.values.saved == widget.values.saved &&
        oldWidget.values.preview == widget.values.preview) {
      return;
    }
    final savedChanged = _savedTo != widget.values.saved;
    final previewChanged =
        _previewTo != widget.values.preview ||
        _markerTo != (widget.values.hasDraft ? 1 : 0);
    final savedNow = _savedValue;
    final previewNow = _previewValue;
    final markerNow = _marker;
    if (savedChanged) {
      _savedFrom = savedNow;
      _savedTo = widget.values.saved;
      _saved.value = _quiet ? 1 : 0;
      if (!_quiet) _saved.forward();
    }
    if (previewChanged) {
      _previewFrom = previewNow;
      _markerFrom = markerNow;
      _previewTo = widget.values.preview;
      _markerTo = widget.values.hasDraft ? 1 : 0;
      _preview.value = _quiet ? 1 : 0;
      if (!_quiet) _preview.forward();
    }
    _syncWave();
  }

  @override
  void dispose() {
    _saved.dispose();
    _preview.dispose();
    _wave.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => IgnorePointer(
    child: ExcludeSemantics(
      child: RepaintBoundary(
        child: CustomPaint(
          key: const ValueKey('budget-pill-fill'),
          painter: _FillPainter(
            repaint: Listenable.merge([_saved, _preview, _wave]),
            saved: () => _savedValue,
            preview: () => _previewValue,
            marker: () => _marker,
            phase: () => _wave.value,
            quiet: _quiet,
            density: MediaQuery.devicePixelRatioOf(context),
            geometry: _geometry,
            color: Theme.of(context).colorScheme.primary,
          ),
          child: const SizedBox.expand(),
        ),
      ),
    ),
  );
}

class _FillPainter extends CustomPainter {
  _FillPainter({
    required Listenable repaint,
    required this.saved,
    required this.preview,
    required this.marker,
    required this.phase,
    required this.quiet,
    required this.density,
    required this.geometry,
    required this.color,
  }) : super(repaint: repaint);
  final double Function() saved, preview, marker, phase;
  final bool quiet;
  final double density;
  final _MarkerGeometry geometry;
  final Color color;
  final _path = Path();
  late final _fill = Paint()..color = color.withValues(alpha: .055);
  late final _mark = Paint()
    ..style = PaintingStyle.stroke
    ..isAntiAlias = true
    ..strokeWidth = 1.5
    ..strokeCap = StrokeCap.round;
  @override
  void paint(Canvas canvas, Size size) {
    final fraction = preview().clamp(0.0, 1.0);
    if (fraction > 0) {
      final edge = size.width * fraction;
      final amplitude = quiet
          ? 0.0
          : 2.0 * math.min(fraction * 25, 1) * math.min((1 - fraction) * 25, 1);
      final center = edge - amplitude;
      final shift = quiet ? 0.0 : phase() * 30;
      _path.reset();
      _path.moveTo(0, -40);
      var y = -37.5 + shift;
      _path.lineTo(center, y);
      for (var i = 0; y < size.height; i++, y += 15) {
        _path.quadraticBezierTo(
          center + (i.isEven ? 2 : -2) * amplitude,
          y + 7.5,
          center,
          y + 15,
        );
      }
      _path.lineTo(0, size.height);
      _path.close();
      canvas.drawPath(_path, _fill);
    }
    if (marker() > 0) {
      _mark.color = color.withValues(alpha: .13 * marker().clamp(0.0, 1.0));
      final x = (size.width * saved())
          .clamp(1.0, math.max(1.0, size.width - 1))
          .toDouble();
      canvas.save();
      canvas.clipRect(Offset.zero & size);
      canvas.translate(x - (quiet ? 0 : 2), quiet ? 0 : phase() * 30);
      canvas.drawPath(geometry.path(size.height, density), _mark);
      canvas.restore();
    }
  }

  @override
  bool shouldRepaint(_FillPainter old) =>
      old.color != color ||
      old.quiet != quiet ||
      old.density != density ||
      old.preview != preview ||
      old.saved != saved ||
      old.marker != marker;
}

/// Retained by State, so typed-value rebuilds do not discard tessellation.
class _MarkerGeometry {
  Path? _cached;
  double? _height, _density;
  Path path(double height, double density) {
    if (_cached != null && _height == height && _density == density) {
      return _cached!;
    }
    // A full wave must contain an integer number of dash/gap pairs.
    // Otherwise resetting the phase at four seconds jumps the dash pattern.
    final period = Path()
      ..moveTo(0, 0)
      ..quadraticBezierTo(4, 7.5, 0, 15)
      ..quadraticBezierTo(-4, 22.5, 0, 30);
    final length = period.computeMetrics().single.length;
    final pairs = math.max(1, (length / (30 / density)).round());
    final dash = length / (pairs * 2);
    final wave = Path()..moveTo(0, -37.5);
    for (var i = 0; i < (height / 15).ceil() + 5; i++) {
      final y = -37.5 + i * 15;
      wave.quadraticBezierTo(i.isEven ? 4 : -4, y + 7.5, 0, y + 15);
    }
    final dashed = Path();
    for (final metric in wave.computeMetrics()) {
      for (var start = 0.0; start < metric.length; start += dash * 2) {
        dashed.addPath(
          metric.extractPath(start, math.min(start + dash, metric.length)),
          Offset.zero,
        );
      }
    }
    _height = height;
    _density = density;
    return _cached = dashed;
  }
}
