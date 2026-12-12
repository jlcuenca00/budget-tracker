import 'package:material_ui/material_ui.dart';

import '../motion.dart';

/// Keeps at most one outgoing mode and never replays for ordinary typing.
class VerticalModeTransition extends StatefulWidget {
  const VerticalModeTransition({
    super.key,
    required this.income,
    required this.child,
    this.revision,
    this.clipBehavior = Clip.hardEdge,
    this.fade = true,
    this.travelFactor = 1,
  });
  final bool income;
  final Widget child;
  final Object? revision;
  final Clip clipBehavior;
  final bool fade;
  final double travelFactor;
  @override
  State<VerticalModeTransition> createState() => _VerticalModeTransitionState();
}

class _VerticalModeTransitionState extends State<VerticalModeTransition>
    with SingleTickerProviderStateMixin {
  late final _controller =
      AnimationController(
        vsync: this,
        duration: const Duration(milliseconds: 260),
        value: 1,
      )..addStatusListener((s) {
        if (s == AnimationStatus.completed && mounted && _previous != null) {
          setState(() => _previous = null);
        }
      });
  late final _curve = CurvedAnimation(
    parent: _controller,
    curve: Curves.easeInOutCubic,
  );
  Widget? _previous;
  @override
  void didUpdateWidget(VerticalModeTransition old) {
    super.didUpdateWidget(old);
    if (old.income == widget.income && old.revision != widget.revision) {
      _previous = null;
      _controller.value = 1;
    }
    if (old.income != widget.income) {
      if (AppMotion.reduced(context)) {
        _previous = null;
        _controller.value = 1;
      } else {
        _previous = old.child;
        _controller.forward(from: 0);
      }
    }
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (AppMotion.reduced(context)) {
      _previous = null;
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
      builder: (context, _) => ClipRect(
        clipBehavior: widget.clipBehavior,
        child: Stack(
          alignment: Alignment.center,
          children: [
            if (_previous != null)
              ExcludeSemantics(
                child: FractionalTranslation(
                  translation: Offset(
                    0,
                    -direction * _curve.value * widget.travelFactor,
                  ),
                  child: IgnorePointer(
                    child: Opacity(
                      opacity: widget.fade ? 1 - _curve.value : 1,
                      child: _previous,
                    ),
                  ),
                ),
              ),
            FractionalTranslation(
              translation: Offset(
                0,
                direction * (1 - _curve.value) * widget.travelFactor,
              ),
              child: Opacity(
                key: const ValueKey('mode-current-opacity'),
                opacity: widget.fade ? _curve.value : 1,
                child: widget.child,
              ),
            ),
          ],
        ),
      ),
    );
  }
}
