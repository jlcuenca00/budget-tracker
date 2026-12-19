import '../currency_scope.dart';

import 'dart:math' as math;

import 'package:flutter/services.dart';
import 'package:flutter/semantics.dart' show CustomSemanticsAction;
import 'package:material_ui/material_ui.dart';

import '../../core/amount_input.dart';
import 'entry_caret.dart';
import '../typography.dart';

/// Uses the text engine's caret metrics for tapping, dragging and keypad edits.
/// It never attaches a system keyboard or paints a second amount copy.
class AmountEditor extends StatefulWidget {
  const AmountEditor({
    super.key,
    required this.input,
    required this.empty,
    required this.income,
    required this.active,
    this.showSign = true,
  });
  final AmountInput input;
  final bool empty;
  final bool income;
  final bool active;
  final bool showSign;

  @override
  State<AmountEditor> createState() => _AmountEditorState();
}

class _AmountEditorState extends State<AmountEditor> {
  final _focus = FocusNode();
  @override
  void dispose() {
    _focus.dispose();
    super.dispose();
  }

  void _move(int position) {
    if (!widget.active) return;
    setState(() => widget.input.moveCursor(position));
  }

  @override
  Widget build(BuildContext context) {
    final value = widget.empty ? '' : widget.input.text;
    final color = Theme.of(context).colorScheme.onSurface;
    final style = DefaultTextStyle.of(context).style
        .merge(AppTypography.amount.copyWith(color: color));
    final painter = TextPainter(
      text: TextSpan(text: value, style: style),
      textDirection: TextDirection.ltr,
      textScaler: MediaQuery.textScalerOf(context),
    )..layout();
    final width = math.max(48.0, painter.width + 8);
    final origin = width - painter.width - 8;
    final cursor = widget.empty ? 0 : widget.input.cursor;
    final x =
        origin +
        painter.getOffsetForCaret(TextPosition(offset: cursor), Rect.zero).dx;
    // Copy the layout before disposing; gesture callbacks create a short-lived
    // painter only when a finger actually moves, never on animation frames.
    final textWidth = painter.width;
    final caretHeight = painter.preferredLineHeight;
    final height = math.max(caretHeight, painter.height);
    painter.dispose();
    void place(Offset point) {
      final layout = TextPainter(
        text: TextSpan(text: value, style: style),
        textDirection: TextDirection.ltr,
        textScaler: MediaQuery.textScalerOf(context),
      )..layout();
      final position = layout
          .getPositionForOffset(Offset(point.dx - origin, 0))
          .offset;
      layout.dispose();
      _focus.requestFocus();
      _move(position);
    }

    return Focus(
      focusNode: _focus,
      onKeyEvent: (_, event) {
        if (!widget.active || event is! KeyDownEvent) {
          return KeyEventResult.ignored;
        }
        final key = event.logicalKey;
        if (key == LogicalKeyboardKey.arrowLeft) {
          _move(widget.input.cursor - 1);
        } else if (key == LogicalKeyboardKey.arrowRight) {
          _move(widget.input.cursor + 1);
        } else if (key == LogicalKeyboardKey.home) {
          _move(0);
        } else if (key == LogicalKeyboardKey.end) {
          _move(value.length);
        } else {
          return KeyEventResult.ignored;
        }
        return KeyEventResult.handled;
      },
      child: Row(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.baseline,
        textBaseline: TextBaseline.alphabetic,
        children: [
          if (!widget.empty) ...[
            Text(
              '${widget.showSign ? (widget.income ? '+' : '−') : ''}${CurrencyScope.of(context).symbol}',
              key: const ValueKey('amount-currency'),
              style: style.copyWith(
                fontFamily: 'Manrope',
                fontSize: 40,
                letterSpacing: 0,
              ),
            ),
            const SizedBox(width: 12),
          ],
          Semantics(
            textField: true,
            excludeSemantics: true,
            customSemanticsActions: widget.active
                ? {
                    const CustomSemanticsAction(label: 'Move caret left'): () =>
                        _move(widget.input.cursor - 1),
                    const CustomSemanticsAction(
                      label: 'Move caret right',
                    ): () =>
                        _move(widget.input.cursor + 1),
                  }
                : null,
            label: widget.empty ? 'Enter amount' : 'Amount $value pesos',
            hint: 'Tap between digits to move the insertion point. Use the keypad to edit.',
            child: GestureDetector(
              key: const ValueKey('amount-edit-target'),
              behavior: HitTestBehavior.opaque,
              onTapUp: widget.active
                  ? (details) => place(details.localPosition)
                  : null,
              onHorizontalDragStart: widget.active
                  ? (details) => place(details.localPosition)
                  : null,
              onHorizontalDragUpdate: widget.active
                  ? (details) => place(details.localPosition)
                  : null,
              child: SizedBox(
                width: width,
                height: height,
                child: Stack(
                  clipBehavior: Clip.none,
                  children: [
                    Positioned(
                      left: origin,
                      width: textWidth,
                      top: 0,
                      child: Text(
                        value,
                        key: const ValueKey('keypad-amount'),
                        style: style,
                        textDirection: TextDirection.ltr,
                        softWrap: false,
                      ),
                    ),
                    Positioned(
                      left: x,
                      top: (height - caretHeight) / 2,
                      child: EntryCaret(
                        key: const ValueKey('amount-caret'),
                        revision: '$value:$cursor',
                        color: color,
                        active: widget.active,
                        height: caretHeight,
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}
