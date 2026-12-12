import 'package:material_ui/material_ui.dart';

import '../motion.dart';

/// Shared partial-height route; the supplied controller links scrolling/dragging.
Future<void> showStatsSheet(
  BuildContext context, {
  required String name,
  required Widget Function(BuildContext, ScrollController) builder,
}) => showModalBottomSheet<void>(
  context: context,
  routeSettings: RouteSettings(name: name),
  isScrollControlled: true,
  useSafeArea: true,
  showDragHandle: true,
  isDismissible: true,
  enableDrag: true,
  barrierColor: Colors.black.withValues(alpha: 0.42),
  sheetAnimationStyle: AppMotion.overlay(context, sheet: true),
  shape: const RoundedRectangleBorder(
    borderRadius: BorderRadius.vertical(top: Radius.circular(32)),
  ),
  clipBehavior: Clip.antiAlias,
  builder: (context) => DraggableScrollableSheet(
    initialChildSize: 0.78,
    minChildSize: 0.30,
    maxChildSize: 0.88,
    expand: false,
    shouldCloseOnMinExtent: true,
    builder: builder,
  ),
);
