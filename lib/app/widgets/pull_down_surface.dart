import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';

/// A fixed top surface grows with its bottom handle; history never translates in.
class PullDownSurface extends StatefulWidget {
  const PullDownSurface({
    super.key,
    required this.controller,
    required this.closedExtent,
    required this.topInset,
    required this.color,
    required this.entry,
    required this.history,
    this.trailingPreview,
    required this.expanded,
    required this.enabled,
    required this.onSettle,
  });
  final AnimationController controller;
  final double closedExtent;
  final double topInset;
  final Color color;
  final Widget entry;
  final Widget history;
  final Widget? trailingPreview;
  final bool expanded;
  final bool enabled;
  final ValueChanged<bool> onSettle;
  static const cornerRadius = 36.0;

  static double openExtent(double height, double closed) =>
      math.max(height - 60, math.min(height - 40, closed + 64));

  @override
  State<PullDownSurface> createState() => _PullDownSurfaceState();
}

class _PullDownSurfaceState extends State<PullDownSurface> {
  bool _atBottom = true;
  double _distance = 0;
  void _finish() {
    if (_distance == 0) return;
    final close = _distance >= 24;
    widget.onSettle(!close);
    _distance = 0;
  }

  @override
  Widget build(BuildContext context) => LayoutBuilder(
    builder: (context, viewport) {
      final end = PullDownSurface.openExtent(
        viewport.maxHeight,
        widget.closedExtent,
      );
      final travel = math.max(1.0, end - widget.closedExtent);
      final historyHeight = math.max(1.0, end - widget.topInset - 48);
      final contents = RepaintBoundary(
        child: Listener(
          onPointerUp: (_) => _finish(),
          onPointerCancel: (_) {
            if (_distance > 0) {
              _distance = 0;
              widget.onSettle(true);
            }
          },
          child: NotificationListener<ScrollNotification>(
            onNotification: (n) {
              if (n.depth != 0 || n.metrics.axis != Axis.vertical) return false;
              _atBottom = n.metrics.pixels <= n.metrics.minScrollExtent + 0.5;
              if (n is OverscrollNotification &&
                  n.dragDetails != null &&
                  n.overscroll < 0 &&
                  _atBottom &&
                  (widget.controller.value >= 0.999 || _distance > 0)) {
                _distance += -n.overscroll;
                widget.controller.stop();
                widget.controller.value =
                    (widget.controller.value + n.overscroll / travel).clamp(
                      0.0,
                      1.0,
                    );
                return true;
              }
              return false;
            },
            child: GestureDetector(
              behavior: HitTestBehavior.opaque,
              onVerticalDragUpdate: (d) {
                if (!widget.enabled ||
                    !_atBottom ||
                    (widget.controller.value < 0.999 && _distance == 0)) {
                  return;
                }
                if (d.delta.dy < 0 || _distance > 0) {
                  _distance = math.max(0, _distance - d.delta.dy);
                  widget.controller.stop();
                  widget.controller.value =
                      (widget.controller.value + d.delta.dy / travel).clamp(
                        0.0,
                        1.0,
                      );
                }
              },
              onVerticalDragEnd: (_) => _finish(),
              onVerticalDragCancel: () {
                if (_distance > 0) {
                  _distance = 0;
                  widget.onSettle(true);
                }
              },
              child: widget.history,
            ),
          ),
        ),
      );
      return AnimatedBuilder(
        animation: widget.controller,
        builder: (context, _) {
          final t = widget.controller.value;
          final extent = widget.closedExtent + (end - widget.closedExtent) * t;
          return PopScope(
            canPop: t == 0,
            onPopInvokedWithResult: (didPop, _) {
              if (!didPop) widget.onSettle(false);
            },
            child: Stack(
              clipBehavior: Clip.hardEdge,
              children: [
                Positioned.fill(
                  child: ExcludeSemantics(
                    excluding: t > 0,
                    child: IgnorePointer(
                      ignoring: t > 0,
                      child: RepaintBoundary(child: widget.entry),
                    ),
                  ),
                ),
                Positioned(
                  top: math.max(0, widget.closedExtent),
                  left: 0,
                  right: 0,
                  bottom: 0,
                  child: IgnorePointer(
                    child: ColoredBox(
                      key: const ValueKey('keypad-dimmer'),
                      color: Colors.black.withValues(alpha: 0.32 * t),
                    ),
                  ),
                ),
                // Continue the existing surface, covering its old curved edge as it grows.
                Positioned(
                  top: widget.closedExtent - PullDownSurface.cornerRadius,
                  left: 0,
                  right: 0,
                  height: math.max(
                    0,
                    extent - widget.closedExtent + PullDownSurface.cornerRadius,
                  ),
                  child: DecoratedBox(
                    decoration: BoxDecoration(
                      color: widget.color,
                      borderRadius: const BorderRadius.vertical(
                        bottom: Radius.circular(PullDownSurface.cornerRadius),
                      ),
                    ),
                  ),
                ),
                Positioned(
                  top: 0,
                  left: 0,
                  right: 0,
                  height: math.max(0, extent),
                  child: ClipRRect(
                    key: const ValueKey('pull-surface'),
                    borderRadius: const BorderRadius.vertical(
                      bottom: Radius.circular(PullDownSurface.cornerRadius),
                    ),
                    child: Stack(
                      children: [
                        Positioned(
                          top: widget.topInset,
                          left: 0,
                          right: 0,
                          height: historyHeight,
                          child: Offstage(
                            offstage: t == 0,
                            child: TickerMode(
                              enabled: t > 0,
                              child: ExcludeSemantics(
                                excluding: t < 1,
                                child: IgnorePointer(
                                  ignoring:
                                      t < 1 &&
                                      _distance == 0 &&
                                      widget.controller.status !=
                                          AnimationStatus.reverse,
                                  child: Transform.translate(
                                    offset: Offset(0, extent - end),
                                    child: Opacity(
                                      key: const ValueKey('history-reveal'),
                                      opacity: ((t - 0.55) / 0.4).clamp(
                                        0.0,
                                        1.0,
                                      ),
                                      child: SizedBox(
                                        key: const ValueKey('history-panel'),
                                        child: contents,
                                      ),
                                    ),
                                  ),
                                ),
                              ),
                            ),
                          ),
                        ),
                        if (widget.trailingPreview != null && t > 0 && t < 0.5)
                          Positioned(
                            bottom: 48,
                            left: 0,
                            right: 0,
                            child: ExcludeSemantics(
                              child: IgnorePointer(
                                child: Opacity(
                                  opacity: (1 - ((t - 0.12) / 0.38)).clamp(
                                    0.0,
                                    1.0,
                                  ),
                                  child: widget.trailingPreview,
                                ),
                              ),
                            ),
                          ),
                        Positioned(
                          bottom: 0,
                          left: 0,
                          right: 0,
                          height: 48,
                          child: ColoredBox(
                            color: widget.color,
                            child: Focus(
                              child: Semantics(
                                label: 'Recent transactions',
                                value: widget.expanded
                                    ? 'Expanded'
                                    : 'Collapsed',
                                increasedValue: 'Expanded',
                                decreasedValue: 'Collapsed',
                                hint: 'Drag down to show transactions. Drag up to return to the keypad.',
                                onIncrease: widget.enabled
                                    ? () => widget.onSettle(true)
                                    : null,
                                onDecrease: widget.enabled
                                    ? () => widget.onSettle(false)
                                    : null,
                                child: GestureDetector(
                                  key: const ValueKey('history-handle'),
                                  behavior: HitTestBehavior.opaque,
                                  onVerticalDragDown: widget.enabled
                                      ? (_) => widget.controller.stop()
                                      : null,
                                  onVerticalDragUpdate: widget.enabled
                                      ? (detail) {
                                          widget.controller.value =
                                              (widget.controller.value +
                                                      detail.delta.dy / travel)
                                                  .clamp(0.0, 1.0);
                                        }
                                      : null,
                                  onVerticalDragCancel: widget.enabled
                                      ? () => widget.onSettle(widget.expanded)
                                      : null,
                                  onVerticalDragEnd: widget.enabled
                                      ? (detail) {
                                          final velocity =
                                              detail.primaryVelocity ?? 0;
                                          widget.onSettle(
                                            velocity > 200 ||
                                                (velocity >= -200 &&
                                                    widget.controller.value >
                                                        0.5),
                                          );
                                        }
                                      : null,
                                  child: Center(
                                    child: Container(
                                      key: const ValueKey(
                                        'history-handle-line',
                                      ),
                                      width: 36,
                                      height: 5,
                                      decoration: BoxDecoration(
                                        color: Theme.of(context)
                                            .colorScheme
                                            .onSurfaceVariant
                                            .withValues(alpha: 0.5),
                                        borderRadius: BorderRadius.circular(8),
                                      ),
                                    ),
                                  ),
                                ),
                              ),
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ],
            ),
          );
        },
      );
    },
  );
}
