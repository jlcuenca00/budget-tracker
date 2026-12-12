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
          const Duration(milliseconds: 120),
        ),
        curve: Curves.easeInOutCubic,
        child: RepaintBoundary(child: child),
        builder: (context, value, child) {
          if (collapse && value == 0) return const SizedBox.shrink();
          final reveal = Transform.translate(
            offset: Offset(6 * (1 - value), 0),
            child: Opacity(opacity: value, child: child),
          );
          if (!collapse) return reveal;
          return ClipRect(
            child: Align(heightFactor: value, child: reveal),
          );
        },
      ),
    ),
  );
}
