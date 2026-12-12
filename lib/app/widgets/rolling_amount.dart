import 'dart:ui' show FontFeature;

import 'package:material_ui/material_ui.dart';

import '../../core/money.dart';
import '../motion.dart';

class RollingAmount extends StatefulWidget {
  const RollingAmount({super.key, required this.amount});

  final int amount;

  @override
  State<RollingAmount> createState() => _RollingAmountState();
}

class _RollingAmountState extends State<RollingAmount>
    with SingleTickerProviderStateMixin {
  late final _motion = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 185),
    value: 1,
  );
  late int _previous = widget.amount;

  @override
  void didUpdateWidget(RollingAmount oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.amount == widget.amount) return;
    _previous = oldWidget.amount;
    if (AppMotion.reduced(context)) {
      _motion.value = 1;
    } else {
      _motion.forward(from: 0);
    }
  }

  @override
  void dispose() {
    _motion.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final current = Money.format(widget.amount);
    final previous = Money.format(_previous).padLeft(current.length);
    final offset = previous.length - current.length;
    const style = TextStyle(
      fontSize: 26,
      fontWeight: FontWeight.w700,
      fontFeatures: [FontFeature.tabularFigures()],
    );
    return AnimatedBuilder(
      animation: _motion,
      builder: (context, _) {
        if (_motion.isCompleted || AppMotion.reduced(context)) {
          return Text(
            current,
            key: const ValueKey('summary-amount'),
            style: style,
          );
        }
        final progress = Curves.easeInOutCubic.transform(_motion.value);
        return Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            for (var i = 0; i < current.length; i++)
              _digit(previous[i + offset], current[i], progress, style),
          ],
        );
      },
    );
  }

  Widget _digit(String before, String after, double progress, TextStyle style) {
    final oldDigit = int.tryParse(before);
    final newDigit = int.tryParse(after);
    if (before == after || oldDigit == null || newDigit == null) {
      return Text(after, style: style);
    }
    final direction = newDigit > oldDigit ? 1.0 : -1.0;
    return ClipRect(
      child: Stack(
        children: [
          FractionalTranslation(
            translation: Offset(0, -direction * progress),
            child: Opacity(
              opacity: 1 - progress,
              child: Text(before, style: style),
            ),
          ),
          FractionalTranslation(
            translation: Offset(0, direction * (1 - progress)),
            child: Opacity(
              opacity: progress,
              child: Text(after, style: style),
            ),
          ),
        ],
      ),
    );
  }
}
