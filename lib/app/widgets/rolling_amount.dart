import '../currency_scope.dart';

import 'dart:ui' as ui;

import 'package:material_ui/material_ui.dart';

import '../motion.dart';
import '../typography.dart';

class RollingAmount extends StatefulWidget {
  const RollingAmount({
    super.key,
    required this.amount,
    this.enableBlur = true,
  });

  final int amount;
  final bool enableBlur;

  @override
  State<RollingAmount> createState() => _RollingAmountState();
}

class _RollingAmountState extends State<RollingAmount>
    with SingleTickerProviderStateMixin {
  late final _motion = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 230),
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
    final current = CurrencyScope.of(context).formatBalance(widget.amount);
    final previous = CurrencyScope.of(context)
        .formatBalance(_previous)
        .padLeft(current.length);
    final offset = previous.length - current.length;
    const style = AppTypography.pillValue;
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
            : Curves.fastOutSlowIn.transform(_motion.value);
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
                      textHeight,
                    ),
                  ),
              ],
            ),
          ),
        );
      },
    );
  }

  Widget _weightedGlyph(String value, TextStyle style) {
    final ink =
        style.color ??
        DefaultTextStyle.of(context).style.color ??
        Theme.of(context).colorScheme.onSurface;
    return Stack(
      clipBehavior: Clip.none,
      children: [
        Text(
          value,
          style: style.copyWith(
            foreground: Paint()
              ..style = PaintingStyle.stroke
              ..strokeWidth = AppTypography.pillInkStroke
              ..strokeJoin = StrokeJoin.round
              ..color = ink,
          ),
          softWrap: false,
          overflow: TextOverflow.visible,
        ),
        Text(
          value,
          style: style,
          softWrap: false,
          overflow: TextOverflow.visible,
        ),
      ],
    );
  }

  Widget _fadedGlyph(String value, TextStyle style, double opacity) {
    final ink =
        style.color ??
        DefaultTextStyle.of(context).style.color ??
        Theme.of(context).colorScheme.onSurface;
    return _weightedGlyph(
      value,
      style.copyWith(color: ink.withValues(alpha: ink.a * opacity)),
    );
  }

  Widget _movingGlyph(
    String value,
    TextStyle style,
    double opacity,
    double progress,
  ) {
    final glyph = _fadedGlyph(value, style, opacity);
    if (!widget.enableBlur || AppMotion.reduced(context)) return glyph;
    final sigma = 1.8 * 4 * progress * (1 - progress);
    return ImageFiltered(
      enabled: sigma > 0.01,
      imageFilter: ui.ImageFilter.blur(sigmaX: 0, sigmaY: sigma),
      child: glyph,
    );
  }

  Widget _digit(
    String before,
    String after,
    double progress,
    TextStyle style,
    double glyphHeight,
  ) {
    if (before == after) {
      return _weightedGlyph(after, style);
    }
    final direction = after.compareTo(before) > 0 ? 1.0 : -1.0;
    if (progress == 1) return _weightedGlyph(after, style);
    return Stack(
      clipBehavior: Clip.none,
      children: [
        Transform.translate(
          offset: Offset(0, -direction * progress * glyphHeight),
          child: _movingGlyph(before, style, 1 - progress, progress),
        ),
        Transform.translate(
          offset: Offset(0, direction * (1 - progress) * glyphHeight),
          child: _movingGlyph(after, style, progress, progress),
        ),
      ],
    );
  }
}
