import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';

/// A fixed top surface grows with its bottom handle; history never translates in.
class PullDownSurface extends StatelessWidget {
  const PullDownSurface({
    super.key,
    required this.controller,
    required this.closedExtent,
    required this.topInset,
    required this.color,
    required this.entry,
    required this.history,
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
  final bool expanded;
  final bool enabled;
  final ValueChanged<bool> onSettle;

  @override
  Widget build(BuildContext context) => LayoutBuilder(
    builder: (context, viewport) {
      final end = viewport.maxHeight - 5;
      final travel = math.max(1.0, end - closedExtent);
      final historyHeight = math.max(1.0, end - topInset - 48);
      final contents = RepaintBoundary(child: history);
      return AnimatedBuilder(
        animation: controller,
        builder: (context, _) {
          final t = controller.value;
          final extent = closedExtent + (end - closedExtent) * t;
          return PopScope(
            canPop: t == 0,
            onPopInvokedWithResult: (didPop, _) {
              if (!didPop) onSettle(false);
            },
            child: Stack(
              clipBehavior: Clip.hardEdge,
              children: [
                Positioned.fill(
                  child: ExcludeSemantics(
                    excluding: t > 0,
                    child: IgnorePointer(
                      ignoring: t > 0,
                      child: RepaintBoundary(child: entry),
                    ),
                  ),
                ),
                Positioned(
                  top: math.max(0, closedExtent),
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
                  top: closedExtent - 24,
                  left: 0,
                  right: 0,
                  height: math.max(0, extent - closedExtent + 24),
                  child: DecoratedBox(
                    decoration: BoxDecoration(
                      color: color,
                      borderRadius: const BorderRadius.vertical(
                        bottom: Radius.circular(24),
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
                      bottom: Radius.circular(24),
                    ),
                    child: Stack(
                      children: [
                        Positioned(
                          top: topInset,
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
                                  ignoring: t < 1,
                                  child: Opacity(
                                    key: const ValueKey('history-reveal'),
                                    opacity: ((t - 0.35) / 0.45).clamp(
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
                        Positioned(
                          bottom: 0,
                          left: 0,
                          right: 0,
                          height: 48,
                          child: ColoredBox(
                            color: color,
                            child: Focus(
                              child: Semantics(
                                label: 'Recent transactions',
                                value: expanded ? 'Expanded' : 'Collapsed',
                                increasedValue: 'Expanded',
                                decreasedValue: 'Collapsed',
                                hint: 'Drag down to show transactions. Drag up to return to the keypad.',
                                onIncrease: enabled
                                    ? () => onSettle(true)
                                    : null,
                                onDecrease: enabled
                                    ? () => onSettle(false)
                                    : null,
                                child: GestureDetector(
                                  key: const ValueKey('history-handle'),
                                  behavior: HitTestBehavior.opaque,
                                  onVerticalDragDown: enabled
                                      ? (_) => controller.stop()
                                      : null,
                                  onVerticalDragUpdate: enabled
                                      ? (detail) {
                                          controller.value =
                                              (controller.value +
                                                      detail.delta.dy / travel)
                                                  .clamp(0.0, 1.0);
                                        }
                                      : null,
                                  onVerticalDragCancel: enabled
                                      ? () => onSettle(expanded)
                                      : null,
                                  onVerticalDragEnd: enabled
                                      ? (detail) {
                                          final velocity =
                                              detail.primaryVelocity ?? 0;
                                          onSettle(
                                            velocity > 200 ||
                                                (velocity >= -200 &&
                                                    controller.value > 0.5),
                                          );
                                        }
                                      : null,
                                  child: Center(
                                    child: Container(
                                      width: 62,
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
