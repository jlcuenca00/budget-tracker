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
  Widget build(BuildContext context) => ExcludeSemantics(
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
          if (collapse && value == 0) return const SizedBox.shrink();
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
