import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';

import '../motion.dart';

/// Standard button gestures/focus own state; only the local paint changes.
class SoftKeySurface extends StatefulWidget {
  const SoftKeySurface({
    super.key,
    required this.buttonKey,
    required this.background,
    required this.foreground,
    required this.child,
    required this.onPressed,
    this.onLongPress,
    this.saving = false,
    this.statesController,
    this.focusNode,
    this.onReleaseComplete,
  });
  final Key buttonKey;
  final Color background;
  final Color foreground;
  final Widget child;
  final VoidCallback? onPressed;
  final VoidCallback? onLongPress;
  final bool saving;
  final WidgetStatesController? statesController;
  final FocusNode? focusNode;
  final VoidCallback? onReleaseComplete;
  @override
  State<SoftKeySurface> createState() => _SoftKeySurfaceState();
}

class _SoftKeySurfaceState extends State<SoftKeySurface> {
  final _owned = WidgetStatesController();
  bool _touch = false;
  Offset? _origin;
  bool _releasePending = false;
  double _paintLevel = 0;
  void _released() {
    if (!_releasePending || _touch || !mounted) return;
    _releasePending = false;
    widget.onReleaseComplete?.call();
  }

  void _activate() {
    _releasePending = true;
    widget.onPressed?.call();
    // A tap completed between frames may have no highlight to animate out.
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted && _paintLevel == 0) _released();
    });
  }

  void _release() {
    if (mounted && _touch) setState(() => _touch = false);
  }

  @override
  void didUpdateWidget(SoftKeySurface old) {
    super.didUpdateWidget(old);
    if (widget.onPressed == null || widget.saving) _touch = false;
  }

  @override
  void dispose() {
    _owned.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => LayoutBuilder(
    builder: (context, bounds) {
      final states = widget.statesController ?? _owned;
      final radius = math.min(bounds.maxWidth, bounds.maxHeight) / 2;
      final scheme = Theme.of(context).colorScheme;
      return Listener(
        onPointerDown: (event) {
          _origin = event.localPosition;
          if (widget.onPressed != null && !widget.saving) {
            setState(() => _touch = true);
          }
        },
        onPointerUp: (_) => _release(),
        onPointerCancel: (_) => _release(),
        onPointerMove: (event) {
          if (!(Offset.zero & bounds.biggest).contains(event.localPosition) ||
              (_origin != null &&
                  (event.localPosition - _origin!).distance > 24)) {
            _release();
          }
        },
        child: FilledButton(
          key: widget.buttonKey,
          statesController: states,
          focusNode: widget.focusNode,
          clipBehavior: Clip.antiAlias,
          onPressed: widget.saving || widget.onPressed == null
              ? null
              : widget.onReleaseComplete == null
              ? widget.onPressed
              : _activate,
          onLongPress: widget.saving ? null : widget.onLongPress,
          style: ButtonStyle(
            minimumSize: const WidgetStatePropertyAll(Size(48, 48)),
            padding: const WidgetStatePropertyAll(EdgeInsets.zero),
            tapTargetSize: MaterialTapTargetSize.padded,
            visualDensity: VisualDensity.standard,
            enableFeedback: false,
            splashFactory: NoSplash.splashFactory,
            animationDuration: AppMotion.duration(
              context,
              const Duration(milliseconds: 140),
            ),
            shape: WidgetStateProperty.resolveWith(
              (s) => RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(
                  (_touch || s.contains(WidgetState.pressed)) &&
                          !s.contains(WidgetState.disabled)
                      ? math.min(22, radius * 0.55)
                      : radius,
                ),
              ),
            ),
            backgroundColor: WidgetStateProperty.resolveWith(
              (s) => widget.saving || !s.contains(WidgetState.disabled)
                  ? widget.background
                  : scheme.surfaceContainerHighest,
            ),
            foregroundColor: WidgetStateProperty.resolveWith(
              (s) => !widget.saving && s.contains(WidgetState.disabled)
                  ? scheme.onSurfaceVariant.withValues(alpha: 0.55)
                  : widget.foreground,
            ),
            overlayColor: const WidgetStatePropertyAll(Colors.transparent),
            side: WidgetStateProperty.resolveWith(
              (s) =>
                  s.contains(WidgetState.focused) &&
                      !s.contains(WidgetState.disabled)
                  ? BorderSide(color: widget.foreground, width: 2)
                  : BorderSide.none,
            ),
          ),
          child: Stack(
            fit: StackFit.expand,
            children: [
              ValueListenableBuilder<Set<WidgetState>>(
                valueListenable: states,
                builder: (context, s, _) => TweenAnimationBuilder<double>(
                  tween: Tween(
                    begin: 0,
                    end:
                        (_touch || s.contains(WidgetState.pressed)) &&
                            !s.contains(WidgetState.disabled)
                        ? 1
                        : 0,
                  ),
                  duration: AppMotion.duration(
                    context,
                    const Duration(milliseconds: 140),
                  ),
                  curve: Curves.easeOutCubic,
                  onEnd: () {
                    if (!_touch && !states.value.contains(WidgetState.pressed))
                      _released();
                  },
                  builder: (context, level, _) {
                    _paintLevel = level;
                    return IgnorePointer(
                      child: DecoratedBox(
                        key: const ValueKey('soft-key-highlight'),
                        decoration: BoxDecoration(
                          gradient: RadialGradient(
                            radius: 0.95,
                            colors: [
                              Colors.white.withValues(alpha: level * 0.26),
                              Colors.white.withValues(alpha: level * 0.12),
                              Colors.white.withValues(alpha: 0),
                            ],
                            stops: const [0, 0.5, 1],
                          ),
                        ),
                      ),
                    );
                  },
                ),
              ),
              Center(child: widget.child),
            ],
          ),
        ),
      );
    },
  );
}
