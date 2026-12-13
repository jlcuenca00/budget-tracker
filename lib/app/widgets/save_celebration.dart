import 'package:material_ui/material_ui.dart';

import '../../core/trial_confetti.dart';
import 'pixel_burst.dart';

/// Trial switch: false restores the original burst for every save kind.
const useExpenseConfettiTrial = true;

class SaveCelebration extends StatelessWidget {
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
  Widget build(BuildContext context) {
    final quiet = reducedMotion || MediaQuery.disableAnimationsOf(context);
    if (useExpenseConfettiTrial && expense && !quiet) {
      return ExpenseConfetti(onCompleted: onCompleted);
    }
    return PixelBurst(
      label: label,
      income: income,
      amount: amount,
      reducedMotion: quiet,
      onCompleted: onCompleted,
    );
  }
}

/// One bounded burst replaces its predecessor; never queues celebrations.
class ExpenseConfetti extends StatefulWidget {
  const ExpenseConfetti({super.key, this.onCompleted});
  final VoidCallback? onCompleted;
  @override
  State<ExpenseConfetti> createState() => _ExpenseConfettiState();
}

class _ExpenseConfettiState extends State<ExpenseConfetti>
    with SingleTickerProviderStateMixin {
  late final AnimationController _time =
      AnimationController(
        vsync: this,
        duration: const Duration(milliseconds: 1500),
      )..addStatusListener((status) {
        if (status == AnimationStatus.completed && mounted) {
          setState(() => _finished = true);
          widget.onCompleted?.call();
        }
      });
  final _paper = trialPaper(0xB0D6E7);
  bool _finished = false;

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
    if (_finished) return const SizedBox.shrink();
    final colors = Theme.of(context).colorScheme;
    final dark = colors.brightness == Brightness.dark;
    return IgnorePointer(
      child: ExcludeSemantics(
        child: RepaintBoundary(
          child: CustomPaint(
            key: const ValueKey('expense-confetti-canvas'),
            painter: _PaperPainter(_time, _paper, [
              colors.primary,
              colors.secondary,
              dark ? const Color(0xFFE9C378) : const Color(0xFF956416),
              dark ? const Color(0xFFA9C4E9) : const Color(0xFF496DA4),
            ], dark),
            child: const SizedBox.expand(),
          ),
        ),
      ),
    );
  }
}

class _PaperPainter extends CustomPainter {
  _PaperPainter(this.time, this.paper, this.colors, this.dark)
    : backs = [
        for (final color in colors)
          Color.lerp(color, dark ? Colors.white : Colors.black, .22)!,
      ],
      super(repaint: time);
  final Animation<double> time;
  final List<TrialPaper> paper;
  final List<Color> colors;
  final List<Color> backs;
  final bool dark;
  final Paint _paint = Paint()..isAntiAlias = true;

  @override
  void paint(Canvas canvas, Size size) {
    if (size.isEmpty) return;
    final scale = (size.width / 390).clamp(.8, 1.4);
    final seconds = time.value * trialConfettiSeconds;
    canvas.save();
    canvas.clipRect(Offset.zero & size);
    for (final piece in paper) {
      final p = piece.at(seconds);
      if (p.alpha <= 0) continue;
      _paint.color =
          (p.flip >= 0 ? colors[piece.colorIndex] : backs[piece.colorIndex])
              .withValues(alpha: p.alpha);
      canvas.save();
      canvas.translate(p.x * size.width, p.y * size.height);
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
      !_sameColors(oldDelegate.colors, colors);

  bool _sameColors(List<Color> a, List<Color> b) {
    for (var i = 0; i < a.length; i++) {
      if (a[i] != b[i]) return false;
    }
    return true;
  }
}
