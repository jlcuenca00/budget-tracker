import 'package:material_ui/material_ui.dart';

import '../motion.dart';

/// Slides the current mode without painting an outgoing copy.
class VerticalModeTransition extends StatefulWidget {
  const VerticalModeTransition({
    super.key,
    required this.income,
    required this.child,
    this.revision,
  });
  final bool income;
  final Widget child;
  final Object? revision;
  @override
  State<VerticalModeTransition> createState() => _VerticalModeTransitionState();
}

class _VerticalModeTransitionState extends State<VerticalModeTransition>
    with SingleTickerProviderStateMixin {
  late final _controller = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 260),
    value: 1,
  );
  late final _curve = CurvedAnimation(
    parent: _controller,
    curve: Curves.easeInOutCubic,
  );
  @override
  void didUpdateWidget(VerticalModeTransition old) {
    super.didUpdateWidget(old);
    if (old.income == widget.income && old.revision != widget.revision) {
      _controller.value = 1;
    }
    if (old.income != widget.income) {
      if (AppMotion.reduced(context)) {
        _controller.value = 1;
      } else {
        _controller.forward(from: 0);
      }
    }
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (AppMotion.reduced(context)) {
      _controller.value = 1;
    }
  }

  @override
  void dispose() {
    _curve.dispose();
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final direction = widget.income ? 1.0 : -1.0;
    return AnimatedBuilder(
      animation: _curve,
      child: RepaintBoundary(child: widget.child),
      builder: (context, child) {
        return ClipRect(
          child: FractionalTranslation(
            key: const ValueKey('mode-current-slide'),
            translation: Offset(0, direction * 0.45 * (1 - _curve.value)),
            child: child,
          ),
        );
      },
    );
  }
}
