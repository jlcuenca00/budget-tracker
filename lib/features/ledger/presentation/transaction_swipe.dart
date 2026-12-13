import 'dart:math' as math;

import 'package:flutter/physics.dart';
import 'package:flutter/semantics.dart' show CustomSemanticsAction;
import 'package:material_ui/material_ui.dart';

import '../../../app/motion.dart';

/// Original Flutter presentation over standard drag/cancel handling.
/// The revealed Delete button is the explicit destructive action.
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
  final Future<void> Function() onDelete;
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
  late final _deleteReveal = AnimationController(
    vsync: this,
    duration: AppMotion.change,
  );
  bool _showDelete = false, _busy = false;
  int _gestureEpoch = 0;
  void _cancelPointer() {
    // This SDK's Dismissible wires drag-end but no drag-cancel callback.
    // A cancelled pointer must never leave a translated/armed financial row.
    _reveal.stop();
    _reveal.value = 0;
    _icon.stop();
    _icon.value = 1;
    _drag.value = (0, DismissDirection.none, false);
    setState(() => _gestureEpoch++);
  }

  void _setDelete(bool visible) {
    setState(() => _showDelete = visible);
    if (AppMotion.reduced(context)) {
      _deleteReveal.value = visible ? 1 : 0;
    } else if (visible) {
      _deleteReveal.forward();
    } else {
      _deleteReveal.reverse();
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
    _drag.value = (details.progress, details.direction, details.reached);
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
    _deleteReveal.dispose();
    _drag.dispose();
    super.dispose();
  }

  _ActionFill _fill(bool edit, {double horizontalOffset = 0}) {
    final colors = Theme.of(context).colorScheme;
    final surface = widget.surfaceColor ?? TransactionSwipeSurface.of(context);
    final action = edit
        ? (colors.brightness == Brightness.dark
              ? const Color(0xFF93CBAA)
              : const Color(0xFF28654B))
        : colors.error;
    final drag = (_drag.value.$1 / 0.28).clamp(0.0, 1.0).toDouble();
    return _ActionFill(
      edit: edit,
      progress: Curves.fastOutSlowIn.transform(_reveal.value),
      base: Color.lerp(surface, action, drag * 0.08)!,
      active: Color.lerp(
        surface,
        action,
        colors.brightness == Brightness.dark ? 0.24 : 0.18,
      )!,
      horizontalOffset: horizontalOffset,
    );
  }

  Widget _background(bool edit) {
    final colors = Theme.of(context).colorScheme;
    return AnimatedBuilder(
      animation: Listenable.merge([_drag, _reveal, _icon]),
      builder: (_, _) => CustomPaint(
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
                    ? (edit
                          ? (colors.brightness == Brightness.dark
                                ? const Color(0xFF93CBAA)
                                : const Color(0xFF28654B))
                          : colors.error)
                    : colors.onSurfaceVariant,
              ),
            ),
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) => Focus(
    onFocusChange: (focused) {
      if (focused && !_showDelete) _setDelete(true);
    },
    child: Semantics(
      hint: 'Swipe right to edit. Swipe left to reveal Delete.',
      customSemanticsActions: {
        const CustomSemanticsAction(label: 'Edit transaction'): widget.onEdit,
        const CustomSemanticsAction(label: 'Inspect transaction'):
            widget.onDetails,
        const CustomSemanticsAction(label: 'Show Delete'): () =>
            _setDelete(true),
      },
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Listener(
            onPointerCancel: (_) => _cancelPointer(),
            child: Dismissible(
              key: ValueKey('swipe-${widget.id}-$_gestureEpoch'),
              direction: _busy
                  ? DismissDirection.none
                  : DismissDirection.horizontal,
              resizeDuration: null,
              movementDuration: AppMotion.duration(context, AppMotion.change),
              dismissThresholds: const {
                DismissDirection.startToEnd: 0.28,
                DismissDirection.endToStart: 0.28,
              },
              onUpdate: _update,
              background: _background(true),
              secondaryBackground: _background(false),
              confirmDismiss: (direction) async {
                if (direction == DismissDirection.startToEnd) {
                  if (_showDelete) _setDelete(false);
                  widget.onEdit();
                } else {
                  _setDelete(true);
                }
                return false;
              },
              child: GestureDetector(
                onLongPress: () => _setDelete(!_showDelete),
                child: LayoutBuilder(
                  builder: (_, constraints) => AnimatedBuilder(
                    animation: Listenable.merge([_drag, _reveal]),
                    child: RepaintBoundary(child: widget.child),
                    builder: (context, child) {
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
          ExcludeFocus(
            excluding: !_showDelete,
            child: ExcludeSemantics(
              excluding: !_showDelete,
              child: IgnorePointer(
                ignoring: !_showDelete || _busy,
                child: SizeTransition(
                  sizeFactor: _deleteReveal,
                  axisAlignment: -1,
                  child: Align(
                    alignment: Alignment.centerRight,
                    child: TextButton.icon(
                      key: ValueKey('delete-transaction-${widget.id}'),
                      style: TextButton.styleFrom(
                        minimumSize: const Size(48, 48),
                        foregroundColor: Theme.of(context).colorScheme.error,
                      ),
                      onPressed: _busy
                          ? null
                          : () async {
                              if (_busy) return;
                              setState(() => _busy = true);
                              try {
                                await widget.onDelete();
                              } finally {
                                if (mounted) setState(() => _busy = false);
                              }
                            },
                      icon: const Icon(Icons.delete_outline),
                      label: const Text('Delete'),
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

class _MovingShape extends CustomClipper<RRect> {
  const _MovingShape(this.distance);
  final double distance;
  @override
  RRect getClip(Size size) {
    final inset = math.min(math.min(distance / 4, 6.0), size.height / 4);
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
    canvas.clipRect(Offset.zero & size);
    canvas.drawRect(Offset.zero & size, Paint()..color = base);
    if (progress == 0) {
      canvas.restore();
      return;
    }
    final origin = Offset(
      (edit ? size.height / 2 : size.width - size.height / 2) -
          horizontalOffset,
      size.height / 2,
    );
    final radius =
        math.sqrt(size.width * size.width + size.height * size.height) *
        progress;
    canvas.drawCircle(
      origin,
      radius,
      Paint()
        ..shader = RadialGradient(
          colors: [active, active.withValues(alpha: 0)],
          stops: const [0.86, 1],
        ).createShader(Rect.fromCircle(center: origin, radius: radius)),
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
