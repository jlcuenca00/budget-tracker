import 'dart:math' as math;

import 'package:flutter/physics.dart';
import 'package:flutter/services.dart';
import 'package:flutter/semantics.dart' show CustomSemanticsAction;
import 'package:material_ui/material_ui.dart';

import '../../../app/motion.dart';

/// Original Flutter presentation over standard drag/cancel handling.
/// Accepted left swipes delete; repository failures leave the row in place.
class TransactionSwipeSurface extends InheritedWidget {
  const TransactionSwipeSurface({
    super.key,
    required this.color,
    required super.child,
  });
  final Color color;
  static Color of(BuildContext context) =>
      context
          .dependOnInheritedWidgetOfExactType<TransactionSwipeSurface>()
          ?.color ??
      Theme.of(context).colorScheme.surface;
  @override
  bool updateShouldNotify(TransactionSwipeSurface old) => color != old.color;
}

/// Carries only presentation progress across AnimatedList's removal handoff.
class TransactionExitState {
  double progress = 0;
}

class TransactionExitScope extends InheritedWidget {
  const TransactionExitScope({
    super.key,
    required this.state,
    this.remaining,
    required super.child,
  });
  final TransactionExitState state;
  final Animation<double>? remaining;
  static TransactionExitScope? of(BuildContext context) =>
      context.dependOnInheritedWidgetOfExactType<TransactionExitScope>();
  @override
  bool updateShouldNotify(TransactionExitScope old) =>
      state != old.state || remaining != old.remaining;
}

class TransactionSwipe extends StatefulWidget {
  const TransactionSwipe({
    super.key,
    required this.id,
    required this.child,
    required this.onEdit,
    required this.onDetails,
    required this.onDelete,
    this.onThreshold,
    this.surfaceColor,
  });
  final String id;
  final Color? surfaceColor;
  final Widget child;
  final VoidCallback onEdit, onDetails;
  final VoidCallback? onThreshold;
  final Future<bool> Function() onDelete;
  @override
  State<TransactionSwipe> createState() => _TransactionSwipeState();
}

class _TransactionSwipeState extends State<TransactionSwipe>
    with TickerProviderStateMixin {
  final _drag = ValueNotifier<(double, DismissDirection, bool)>((
    0,
    DismissDirection.none,
    false,
  ));
  late final _reveal = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 400),
    reverseDuration: AppMotion.close,
  );
  late final _icon = AnimationController.unbounded(vsync: this, value: 1);
  bool _busy = false, _deleted = false;
  int _gestureEpoch = 0;
  Future<bool>? _pendingDelete;
  bool _released = false;
  TransactionExitState? _exitState;
  void _cancelPointer() {
    // This SDK's Dismissible wires drag-end but no drag-cancel callback.
    // A cancelled pointer must never leave a translated/armed financial row.
    _released = false;
    _reveal.stop();
    _reveal.value = 0;
    _icon.stop();
    _icon.value = 1;
    _drag.value = (0, DismissDirection.none, false);
    setState(() => _gestureEpoch++);
  }

  Future<bool> _delete() async {
    if (_busy || _deleted) return false;
    setState(() => _busy = true);
    try {
      final deleted = await widget.onDelete();
      if (mounted && deleted) setState(() => _deleted = true);
      return deleted;
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _pulse() async {
    _icon.value = 0.8;
    try {
      await _icon
          .animateWith(
            SpringSimulation(
              const SpringDescription(mass: 1, stiffness: 700, damping: 24),
              0.8,
              1.25,
              0,
            ),
          )
          .orCancel;
      if (!mounted || !_drag.value.$3) return;
      await _icon
          .animateWith(
            SpringSimulation(
              const SpringDescription(mass: 1, stiffness: 700, damping: 30),
              _icon.value,
              1,
              0,
            ),
          )
          .orCancel;
    } on TickerCanceled {
      /* A reversed/cancelled gesture supersedes the pulse. */
    }
  }

  void _update(DismissUpdateDetails details) {
    final before = _drag.value;
    _exitState?.progress = details.direction == DismissDirection.endToStart
        ? details.progress
        : 0;
    _drag.value = (details.progress, details.direction, details.reached);
    // Let Dismissible decide fling/threshold acceptance. Only an advancing
    // left exit after release can start a write; a reversing/cancelled drag cannot.
    if (_released &&
        details.direction == DismissDirection.endToStart &&
        details.progress > before.$1 &&
        _pendingDelete == null) {
      _pendingDelete = _delete();
    }
    final activated =
        details.reached && (!before.$3 || before.$2 != details.direction);
    if (activated) {
      widget.onThreshold?.call();
      if (AppMotion.reduced(context)) {
        _reveal.value = 1;
        _icon.value = 1;
      } else {
        _reveal.forward(from: 0);
        _pulse();
      }
    } else if (!details.reached && before.$3) {
      _icon.stop();
      _icon.value = 1;
      if (AppMotion.reduced(context)) {
        _reveal.value = 0;
      } else {
        _reveal.reverse();
      }
    }
  }

  @override
  void dispose() {
    _reveal.dispose();
    _icon.dispose();
    _drag.dispose();
    super.dispose();
  }

  _ActionFill _fill(bool edit, {double horizontalOffset = 0}) {
    final colors = Theme.of(context).colorScheme;
    return _ActionFill(
      edit: edit,
      progress: Curves.fastOutSlowIn.transform(_reveal.value),
      base: edit ? colors.tertiaryContainer : colors.errorContainer,
      active: edit ? colors.tertiary : colors.error,
      horizontalOffset: horizontalOffset,
    );
  }

  Widget _background(bool edit) {
    final colors = Theme.of(context).colorScheme;
    return AnimatedBuilder(
      animation: Listenable.merge([_drag, _reveal, _icon]),
      builder: (_, _) => CustomPaint(
        key: ValueKey(
          'swipe-action-fill-${edit ? 'edit' : 'delete'}-${widget.id}',
        ),
        painter: _fill(edit),
        child: Align(
          alignment: edit ? Alignment.centerLeft : Alignment.centerRight,
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 18),
            child: Transform.scale(
              scale: _icon.value,
              child: Icon(
                edit ? Icons.edit_outlined : Icons.delete_outline,
                key: ValueKey(
                  'swipe-${edit ? 'edit' : 'delete'}-icon-${widget.id}',
                ),
                color: _drag.value.$3
                    ? (edit ? colors.onTertiary : colors.onError)
                    : (edit
                          ? colors.onTertiaryContainer
                          : colors.onErrorContainer),
              ),
            ),
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final exit = TransactionExitScope.of(context);
    _exitState = exit?.state;
    if (exit?.remaining case final remaining?) {
      final start = exit!.state.progress.clamp(0.0, 1.0);
      return AnimatedBuilder(
        animation: remaining,
        child: widget.child,
        builder: (_, child) => ClipRect(
          child: ColoredBox(
            color: Theme.of(context).colorScheme.error,
            child: FractionalTranslation(
              translation: Offset(
                -(start + (1 - start) * (1 - remaining.value)),
                0,
              ),
              child: child,
            ),
          ),
        ),
      );
    }
    return Focus(
      onKeyEvent: (_, event) {
        if (_busy || _deleted || event is! KeyDownEvent)
          return KeyEventResult.ignored;
        if (event.logicalKey == LogicalKeyboardKey.enter) {
          widget.onEdit();
        } else if (event.logicalKey == LogicalKeyboardKey.delete) {
          _delete();
        } else {
          return KeyEventResult.ignored;
        }
        return KeyEventResult.handled;
      },
      child: Semantics(
        hint: 'Swipe right to edit. Swipe left to delete. Undo is available afterward.',
        customSemanticsActions: {
          const CustomSemanticsAction(label: 'Edit transaction'): widget.onEdit,
          const CustomSemanticsAction(label: 'Inspect transaction'):
              widget.onDetails,
          const CustomSemanticsAction(label: 'Delete transaction'): _delete,
        },
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Listener(
              onPointerDown: (_) {
                _released = false;
                _pendingDelete = null;
              },
              onPointerUp: (_) => _released = true,
              onPointerCancel: (_) => _cancelPointer(),
              child: AbsorbPointer(
                absorbing: _busy || _deleted,
                child: Dismissible(
                  key: ValueKey('swipe-${widget.id}-$_gestureEpoch'),
                  direction: DismissDirection.horizontal,
                  resizeDuration: null,
                  movementDuration: AppMotion.duration(
                    context,
                    const Duration(milliseconds: 240),
                  ),
                  dismissThresholds: const {
                    DismissDirection.startToEnd: 0.28,
                    DismissDirection.endToStart: 0.28,
                  },
                  onUpdate: _update,
                  background: _background(true),
                  secondaryBackground: _background(false),
                  confirmDismiss: (direction) async {
                    if (direction == DismissDirection.startToEnd) {
                      widget.onEdit();
                    } else {
                      await (_pendingDelete ??= _delete());
                    }
                    return false;
                  },
                  child: GestureDetector(
                    onLongPress: widget.onDetails,
                    child: LayoutBuilder(
                      builder: (_, constraints) => AnimatedBuilder(
                        animation: Listenable.merge([_drag, _reveal]),
                        child: RepaintBoundary(child: widget.child),
                        builder: (context, child) {
                          if (_deleted)
                            return ColoredBox(
                              color: Theme.of(context).colorScheme.error,
                              child: Visibility(
                                visible: false,
                                maintainSize: true,
                                maintainState: true,
                                maintainAnimation: true,
                                child: child!,
                              ),
                            );
                          final value = _drag.value;
                          final edit = value.$2 == DismissDirection.startToEnd;
                          final offset =
                              value.$1 * constraints.maxWidth * (edit ? 1 : -1);
                          final distance = AppMotion.reduced(context)
                              ? 0.0
                              : offset.abs();
                          return CustomPaint(
                            key: ValueKey('swipe-underlay-${widget.id}'),
                            painter: value.$1 == 0
                                ? null
                                : _fill(edit, horizontalOffset: offset),
                            child: ClipRRect(
                              key: ValueKey('swipe-surface-${widget.id}'),
                              clipper: _MovingShape(distance),
                              child: ColoredBox(
                                color:
                                    widget.surfaceColor ??
                                    TransactionSwipeSurface.of(context),
                                child: child,
                              ),
                            ),
                          );
                        },
                      ),
                    ),
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _MovingShape extends CustomClipper<RRect> {
  const _MovingShape(this.distance);
  final double distance;
  @override
  RRect getClip(Size size) {
    final inset = math.min(math.min(distance / 4, 4.0), size.height / 4);
    return RRect.fromRectAndRadius(
      Rect.fromLTWH(0, inset, size.width, size.height - inset * 2),
      Radius.circular(math.min(distance, 16.0)),
    );
  }

  @override
  bool shouldReclip(_MovingShape old) => old.distance != distance;
}

class _ActionFill extends CustomPainter {
  _ActionFill({
    required this.edit,
    required this.progress,
    required this.base,
    required this.active,
    this.horizontalOffset = 0,
  });
  final bool edit;
  final double progress, horizontalOffset;
  final Color base, active;
  @override
  void paint(Canvas canvas, Size size) {
    canvas.save();
    // The full-coverage backing has square bounds. AA at fractional row
    // heights can expose a one-pixel seam; round only the foreground surface.
    canvas.clipRect(Offset.zero & size, doAntiAlias: false);
    canvas.drawRect(
      Offset.zero & size,
      Paint()
        ..color = base
        ..isAntiAlias = false,
    );
    if (progress == 0) {
      canvas.restore();
      return;
    }
    final origin = Offset(
      (edit ? size.height / 2 : size.width - size.height / 2) -
          horizontalOffset,
      size.height / 2,
    );
    canvas.drawCircle(
      origin,
      math.sqrt(size.width * size.width + size.height * size.height) * progress,
      Paint()..color = active,
    );
    canvas.restore();
  }

  @override
  bool shouldRepaint(_ActionFill old) =>
      old.progress != progress ||
      old.edit != edit ||
      old.base != base ||
      old.active != active ||
      old.horizontalOffset != horizontalOffset;
}
