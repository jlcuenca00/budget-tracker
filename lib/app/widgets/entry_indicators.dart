import 'package:material_ui/material_ui.dart';

import '../motion.dart';

/// Keep the row's geometry stable while revealing optional entry controls.
class EntryIndicators extends StatelessWidget {
  const EntryIndicators({
    super.key,
    required this.visible,
    required this.child,
    this.collapse = false,
  });
  final bool visible;
  final Widget child;
  final bool collapse;

  @override
  Widget build(BuildContext context) => collapse
      ? _RecoveryReveal(visible: visible, child: child)
      : ExcludeSemantics(
          excluding: !visible,
          child: IgnorePointer(
            ignoring: !visible,
            child: TweenAnimationBuilder<double>(
              tween: Tween(begin: 0, end: visible ? 1 : 0),
              duration: AppMotion.duration(
                context,
                const Duration(milliseconds: 105),
              ),
              curve: Curves.easeInOutCubic,
              child: RepaintBoundary(child: child),
              builder: (context, value, child) {
                // Keep bounds fixed while painting the fade and slide.
                return Transform.translate(
                  offset: Offset(12 * (1 - value), 0),
                  child: Opacity(opacity: value, child: child),
                );
              },
            ),
          ),
        );
}

class _RecoveryReveal extends StatefulWidget {
  const _RecoveryReveal({required this.visible, required this.child});
  final bool visible;
  final Widget child;

  @override
  State<_RecoveryReveal> createState() => _RecoveryRevealState();
}

class _RecoveryRevealState extends State<_RecoveryReveal>
    with SingleTickerProviderStateMixin {
  late final _motion =
      AnimationController(
        vsync: this,
        duration: const Duration(milliseconds: 125),
        value: widget.visible ? 1 : 0,
      )..addStatusListener((status) {
        if (mounted && status == AnimationStatus.dismissed) setState(() {});
      });
  late final _opacity = _motion.drive(CurveTween(curve: Curves.easeOut));
  late final _slide = _opacity.drive(
    Tween(begin: const Offset(0.045, 0), end: Offset.zero),
  );

  @override
  void didUpdateWidget(_RecoveryReveal oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.visible != widget.visible) _sync();
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _sync();
  }

  void _sync() {
    if (AppMotion.reduced(context)) {
      _motion.value = widget.visible ? 1 : 0;
    } else if (widget.visible) {
      _motion.forward();
    } else {
      _motion.reverse();
    }
  }

  @override
  void dispose() {
    _motion.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => Offstage(
    offstage: _motion.isDismissed && !widget.visible,
    child: ExcludeSemantics(
      excluding: !widget.visible,
      child: IgnorePointer(
        ignoring: !widget.visible,
        child: SlideTransition(
          position: _slide,
          child: FadeTransition(
            opacity: _opacity,
            child: RepaintBoundary(child: widget.child),
          ),
        ),
      ),
    ),
  );
}
