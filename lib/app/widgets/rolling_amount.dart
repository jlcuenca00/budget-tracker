import 'package:material_ui/material_ui.dart';

import '../../core/money.dart';
import '../motion.dart';

class RollingAmount extends StatefulWidget {
  const RollingAmount({
    super.key,
    required this.amount,
    this.travelDistance = 68,
  });

  final int amount;
  final double travelDistance;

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
  double? _widthFrom;
  double? _displayWidth;

  @override
  void didUpdateWidget(RollingAmount oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.amount == widget.amount) return;
    _widthFrom = _displayWidth;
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
    const style = TextStyle(fontSize: 26, fontWeight: FontWeight.w700);
    final painter = TextPainter(
      text: TextSpan(
        text: current,
        style: DefaultTextStyle.of(context).style.merge(style),
      ),
      textDirection: Directionality.of(context),
      textScaler: MediaQuery.textScalerOf(context),
    )..layout();
    final widths = <double>[];
    for (final character in current.split('')) {
      painter.text = TextSpan(
        text: character,
        style: DefaultTextStyle.of(context).style.merge(style),
      );
      painter.layout();
      widths.add(painter.width);
    }
    final textHeight = painter.height;
    painter.dispose();
    final targetWidth = widths.fold<double>(0, (sum, width) => sum + width);
    final startWidth = _widthFrom ?? targetWidth;
    return AnimatedBuilder(
      animation: _motion,
      builder: (context, _) {
        final progress = AppMotion.reduced(context)
            ? 1.0
            : Curves.easeInOutCubic.transform(_motion.value);
        final width = startWidth + (targetWidth - startWidth) * progress;
        _displayWidth = width;
        return SizedBox(
          key: const ValueKey('summary-amount'),
          width: width,
          height: textHeight,
          child: OverflowBox(
            alignment: Alignment.centerRight,
            minWidth: targetWidth,
            maxWidth: targetWidth,
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                for (var i = 0; i < current.length; i++)
                  SizedBox(
                    width: widths[i],
                    child: _digit(
                      previous[i + offset],
                      current[i],
                      progress,
                      style,
                    ),
                  ),
              ],
            ),
          ),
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
    if (progress == 1) return Text(after, style: style);
    return Stack(
      clipBehavior: Clip.none,
      children: [
        Transform.translate(
          offset: Offset(0, -direction * progress * widget.travelDistance),
          child: Text(
            before,
            style: style,
            softWrap: false,
            overflow: TextOverflow.visible,
          ),
        ),
        Transform.translate(
          offset: Offset(0, direction * (1 - progress) * widget.travelDistance),
          child: Text(
            after,
            style: style,
            softWrap: false,
            overflow: TextOverflow.visible,
          ),
        ),
      ],
    );
  }
}
