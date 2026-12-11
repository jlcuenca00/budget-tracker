import 'package:material_ui/material_ui.dart';

import '../motion.dart';

/// Animates only navigation changes, never ordinary ledger stream updates.
class PageTransition extends StatefulWidget {
  const PageTransition({
    super.key,
    required this.page,
    required this.child,
    this.fade = true,
  });
  final int page;
  final Widget child;
  final bool fade;

  @override
  State<PageTransition> createState() => _PageTransitionState();
}

class _PageTransitionState extends State<PageTransition>
    with SingleTickerProviderStateMixin {
  late final _controller = AnimationController(
    vsync: this,
    duration: AppMotion.open,
    value: 1,
  );
  late final _curve = CurvedAnimation(
    parent: _controller,
    curve: AppMotion.enter,
  );
  double _direction = 1;

  @override
  void didUpdateWidget(PageTransition oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.page != oldWidget.page) {
      _direction = widget.page > oldWidget.page ? 1 : -1;
      if (MediaQuery.disableAnimationsOf(context)) {
        _controller.value = 1;
      } else {
        _controller.forward(from: 0);
      }
    }
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (MediaQuery.disableAnimationsOf(context)) _controller.value = 1;
  }

  @override
  void dispose() {
    _curve.dispose();
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    if (MediaQuery.disableAnimationsOf(context)) return widget.child;
    return ClipRect(
      child: AnimatedBuilder(
        animation: _curve,
        child: RepaintBoundary(child: widget.child),
        builder: (context, child) => Transform.translate(
          offset: Offset(16 * _direction * (1 - _curve.value), 0),
          child: widget.fade
              ? FadeTransition(opacity: _curve, child: child)
              : child,
        ),
      ),
    );
  }
}
