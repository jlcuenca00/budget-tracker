import 'package:material_ui/material_ui.dart';
import 'package:flutter/rendering.dart' show MatrixUtils;

import '../../core/trial_confetti.dart';
import 'pixel_burst.dart';

/// Trial switch: false leaves only the unchanged original pixel animation.
const useSaveConfettiTrial = true;

class SaveCelebration extends StatefulWidget {
  const SaveCelebration({
    super.key,
    required this.label,
    required this.income,
    required this.expense,
    required this.amount,
    required this.reducedMotion,
    this.onCompleted,
  });
  final String label;
  final bool income, expense, reducedMotion;
  final int amount;
  final VoidCallback? onCompleted;
  @override
  State<SaveCelebration> createState() => _SaveCelebrationState();
}

class _SaveCelebrationState extends State<SaveCelebration> {
  final _portal = OverlayPortalController();
  bool _wantPaper = false, _paperDone = false, _pixelDone = false;
  bool _scheduled = false, _completed = false;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _wantPaper =
        useSaveConfettiTrial &&
        (widget.expense || widget.income) &&
        !widget.reducedMotion &&
        !MediaQuery.disableAnimationsOf(context) &&
        TickerMode.of(context);
    if (!_wantPaper) {
      _paperDone = true;
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (!mounted) return;
        _portal.hide();
        _finish();
      });
    } else if (!_scheduled && !_paperDone) {
      _scheduled = true;
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted && _wantPaper && !_paperDone) _portal.show();
      });
    }
  }

  void _finish() {
    if (!_completed && _pixelDone && _paperDone) {
      _completed = true;
      widget.onCompleted?.call();
    }
  }

  @override
  Widget build(BuildContext context) => OverlayPortal.overlayChildLayoutBuilder(
    controller: _portal,
    overlayLocation: OverlayChildLocation.rootOverlay,
    overlayChildBuilder: (context, info) => Positioned.fill(
      child: PaperConfetti(
        anchor: MatrixUtils.transformRect(
          info.childPaintTransform,
          Offset.zero & info.childSize,
        ),
        income: widget.income,
        onCompleted: () {
          _paperDone = true;
          _portal.hide();
          _finish();
        },
      ),
    ),
    child: SizedBox.expand(
      child: PixelBurst(
        label: widget.label,
        income: widget.income,
        amount: widget.amount,
        reducedMotion:
            widget.reducedMotion || MediaQuery.disableAnimationsOf(context),
        onCompleted: () {
          _pixelDone = true;
          _finish();
        },
      ),
    ),
  );
}

/// A viewport-sized, pointer-transparent layer tied to its owning save event.
class PaperConfetti extends StatefulWidget {
  const PaperConfetti({
    super.key,
    required this.anchor,
    required this.income,
    this.onCompleted,
  });
  final Rect anchor;
  final bool income;
  final VoidCallback? onCompleted;
  @override
  State<PaperConfetti> createState() => _PaperConfettiState();
}

class _PaperConfettiState extends State<PaperConfetti>
    with SingleTickerProviderStateMixin {
  late final _time =
      AnimationController(
        vsync: this,
        duration: const Duration(milliseconds: 1500),
      )..addStatusListener((status) {
        if (status == AnimationStatus.completed && mounted)
          widget.onCompleted?.call();
      });
  final _paper = trialPaper(0xB0D6E7);
  @override
  void initState() {
    super.initState();
    _time.forward();
  }

  @override
  void dispose() {
    _time.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    final dark = colors.brightness == Brightness.dark;
    return IgnorePointer(
      child: ExcludeSemantics(
        child: RepaintBoundary(
          child: CustomPaint(
            key: const ValueKey('save-confetti-canvas'),
            painter: _PaperPainter(
              _time,
              _paper,
              [
                colors.primary,
                colors.secondary,
                dark ? const Color(0xFFE9C378) : const Color(0xFF956416),
                dark ? const Color(0xFFA9C4E9) : const Color(0xFF496DA4),
              ],
              dark,
              widget.anchor,
              widget.income,
            ),
            child: const SizedBox.expand(),
          ),
        ),
      ),
    );
  }
}

class _PaperPainter extends CustomPainter {
  _PaperPainter(
    this.time,
    this.paper,
    this.colors,
    this.dark,
    this.anchor,
    this.income,
  ) : backs = [
        for (final color in colors)
          Color.lerp(color, dark ? Colors.white : Colors.black, .22)!,
      ],
      super(repaint: time);
  final Animation<double> time;
  final List<TrialPaper> paper;
  final List<Color> colors;
  final List<Color> backs;
  final bool dark;
  final Rect anchor;
  final bool income;
  final Paint _paint = Paint()..isAntiAlias = true;

  @override
  void paint(Canvas canvas, Size size) {
    if (size.isEmpty) return;
    final scale = (anchor.width / 390).clamp(.8, 1.4);
    final seconds = time.value * trialConfettiSeconds;
    canvas.save();
    canvas.clipRect(Offset.zero & size);
    for (final piece in paper) {
      final p = piece.at(seconds, income: income);
      if (p.alpha <= 0) continue;
      _paint.color =
          (p.flip >= 0 ? colors[piece.colorIndex] : backs[piece.colorIndex])
              .withValues(alpha: p.alpha);
      canvas.save();
      canvas.translate(
        anchor.left + p.x * anchor.width,
        anchor.top + p.y * anchor.height,
      );
      canvas.rotate(p.angle);
      // Flip the painted paper without a blur, saveLayer or widget transform.
      canvas.scale(p.flip.abs().clamp(.12, 1.0), 1);
      canvas.drawRect(
        Rect.fromCenter(
          center: Offset.zero,
          width: piece.width * scale,
          height: piece.height * scale,
        ),
        _paint,
      );
      canvas.restore();
    }
    canvas.restore();
  }

  @override
  bool shouldRepaint(_PaperPainter oldDelegate) =>
      oldDelegate.time != time ||
      oldDelegate.paper != paper ||
      oldDelegate.dark != dark ||
      oldDelegate.anchor != anchor ||
      oldDelegate.income != income ||
      !_sameColors(oldDelegate.colors, colors);

  bool _sameColors(List<Color> a, List<Color> b) {
    for (var i = 0; i < a.length; i++) {
      if (a[i] != b[i]) return false;
    }
    return true;
  }
}
