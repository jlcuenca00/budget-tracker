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
  double get _savedValue =>
      _savedFrom +
      (_savedTo - _savedFrom) * Curves.easeInOutCubic.transform(_saved.value);
  double get _previewValue =>
      _previewFrom +
      (_previewTo - _previewFrom) *
          Curves.easeInOutCubic.transform(_preview.value);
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
        TickerMode.of(context) &&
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
        oldWidget.values.preview == widget.values.preview)
      return;
    _savedFrom = _savedValue;
    _previewFrom = _previewValue;
    _markerFrom = _marker;
    _savedTo = widget.values.saved;
    _previewTo = widget.values.preview;
    _markerTo = widget.values.hasDraft ? 1 : 0;
    if (_quiet) {
      _saved.value = 1;
      _preview.value = 1;
    } else {
      _saved.forward(from: 0);
      _preview.forward(from: 0);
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
    required this.color,
  }) : super(repaint: repaint);
  final double Function() saved, preview, marker, phase;
  final bool quiet;
  final Color color;
  final _path = Path();
  late final _fill = Paint()..color = color.withValues(alpha: .16);
  late final _mark = Paint()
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
      double x(double y) =>
          edge +
          math.sin(y / 30 * math.pi * 2 + phase() * math.pi * 2) * amplitude;
      _path.reset();
      _path.moveTo(0, 0);
      _path.lineTo(x(0), 0);
      for (var y = 4.0; y < size.height; y += 4) {
        _path.lineTo(x(y), y);
      }
      _path.lineTo(x(size.height), size.height);
      _path.lineTo(0, size.height);
      _path.close();
      canvas.drawPath(_path, _fill);
    }
    if (marker() > 0) {
      _mark.color = color.withValues(alpha: .42 * marker().clamp(0.0, 1.0));
      final x = (size.width * saved())
          .clamp(1.0, math.max(1.0, size.width - 1))
          .toDouble();
      const spacing = 12.0;
      final shift = quiet ? 0.0 : (phase() * spacing * 2) % spacing;
      double markerX(double y) =>
          x +
          (quiet
              ? 0.0
              : math.sin(y / 30 * math.pi * 2 + phase() * math.pi * 2) * 1.25);
      for (var y = -spacing + shift; y < size.height + spacing; y += spacing) {
        canvas.drawLine(
          Offset(markerX(y - 2.5), y - 2.5),
          Offset(markerX(y + 2.5), y + 2.5),
          _mark,
        );
      }
    }
  }

  @override
  bool shouldRepaint(_FillPainter old) =>
      old.color != color ||
      old.quiet != quiet ||
      old.preview != preview ||
      old.saved != saved ||
      old.marker != marker;
}
