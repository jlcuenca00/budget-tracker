import 'package:material_ui/material_ui.dart';

import '../motion.dart';

/// Shallow depth cues for content passing under fixed surfaces, not text fades.
class ScrollEdgeShadows extends StatefulWidget {
  const ScrollEdgeShadows({
    super.key,
    required this.controller,
    required this.child,
  });
  final ScrollController controller;
  final Widget child;
  @override
  State<ScrollEdgeShadows> createState() => _ScrollEdgeShadowsState();
}

class _ScrollEdgeShadowsState extends State<ScrollEdgeShadows> {
  final _edges = ValueNotifier<(bool, bool)>((false, false));
  bool _scheduled = false;
  @override
  void initState() {
    super.initState();
    widget.controller.addListener(_scheduleSync);
    _scheduleSync();
  }

  @override
  void didUpdateWidget(ScrollEdgeShadows oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.controller != widget.controller) {
      oldWidget.controller.removeListener(_scheduleSync);
      widget.controller.addListener(_scheduleSync);
    }
    _scheduleSync();
  }

  void _scheduleSync() {
    if (_scheduled) return;
    _scheduled = true;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      _scheduled = false;
      if (!mounted) return;
      if (!widget.controller.hasClients ||
          !widget.controller.position.hasContentDimensions) {
        _edges.value = (false, false);
        return;
      }
      final metrics = widget.controller.position;
      final reversed = metrics.axisDirection == AxisDirection.up;
      _edges.value = reversed
          ? (metrics.extentAfter > 0.5, metrics.extentBefore > 0.5)
          : (metrics.extentBefore > 0.5, metrics.extentAfter > 0.5);
    });
  }

  @override
  void dispose() {
    widget.controller.removeListener(_scheduleSync);
    _edges.dispose();
    super.dispose();
  }

  Widget _shadow(BuildContext context, bool top, bool visible) {
    final alpha = Theme.of(context).brightness == Brightness.dark ? 0.24 : 0.12;
    return Positioned(
      top: top ? 0 : null,
      bottom: top ? null : 0,
      left: 0,
      right: 0,
      height: 6,
      child: IgnorePointer(
        child: ExcludeSemantics(
          child: TweenAnimationBuilder<double>(
            tween: Tween(end: visible ? alpha : 0),
            duration: AppMotion.duration(context, AppMotion.touch),
            builder: (_, value, _) => DecoratedBox(
              key: ValueKey('recent-shadow-${top ? 'top' : 'bottom'}'),
              decoration: BoxDecoration(
                gradient: LinearGradient(
                  begin: top ? Alignment.topCenter : Alignment.bottomCenter,
                  end: top ? Alignment.bottomCenter : Alignment.topCenter,
                  colors: [
                    Colors.black.withValues(alpha: value),
                    Colors.black.withValues(alpha: 0),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) =>
      NotificationListener<ScrollMetricsNotification>(
        onNotification: (notification) {
          if (notification.depth == 0 &&
              notification.metrics.axis == Axis.vertical)
            _scheduleSync();
          return false;
        },
        child: ValueListenableBuilder<(bool, bool)>(
          valueListenable: _edges,
          child: widget.child,
          builder: (context, edges, child) => Stack(
            fit: StackFit.expand,
            children: [
              child!,
              _shadow(context, true, edges.$1),
              _shadow(context, false, edges.$2),
            ],
          ),
        ),
      );
}
