import 'package:material_ui/material_ui.dart';
import 'package:flutter/services.dart';

import '../motion.dart';

/// Settings follows its top-origin transaction surface; Insights stays below.
Future<void> showTopPanel(
  BuildContext context, {
  required String name,
  Color? color,
  required Widget Function(BuildContext, ScrollController) builder,
}) => showGeneralDialog<void>(
  context: context,
  routeSettings: RouteSettings(name: name),
  barrierDismissible: true,
  barrierLabel: MaterialLocalizations.of(context).modalBarrierDismissLabel,
  barrierColor: Colors.black.withValues(alpha: 0.42),
  transitionDuration: AppMotion.duration(context, AppMotion.open),
  transitionBuilder: (context, animation, _, child) => SlideTransition(
    position: animation
        .drive(
          CurveTween(
            curve: animation.status == AnimationStatus.reverse
                ? AppMotion.reverseExit
                : AppMotion.enter,
          ),
        )
        .drive(Tween<Offset>(begin: const Offset(0, -1), end: Offset.zero)),
    child: child,
  ),
  pageBuilder: (_, _, _) => _TopPanel(builder: builder, color: color),
);

class _TopPanel extends StatefulWidget {
  const _TopPanel({required this.builder, this.color});
  final Widget Function(BuildContext, ScrollController) builder;
  final Color? color;
  @override
  State<_TopPanel> createState() => _TopPanelState();
}

class _TopPanelState extends State<_TopPanel> {
  final _scroll = ScrollController();
  final _drag = ValueNotifier<(double, bool)>((0, false));
  @override
  void dispose() {
    _scroll.dispose();
    _drag.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => Align(
    alignment: Alignment.topCenter,
    child: LayoutBuilder(
      builder: (context, constraints) {
        final topInset = MediaQuery.viewPaddingOf(context).top;
        final height = topInset + (constraints.maxHeight - topInset) * 0.78;
        final panelColor =
            widget.color ??
            (Theme.of(context).brightness == Brightness.dark
                ? const Color(0xFF39312C)
                : const Color(0xFFF9F2E9));
        final darkPanel =
            ThemeData.estimateBrightnessForColor(panelColor) == Brightness.dark;
        final content = AnnotatedRegion<SystemUiOverlayStyle>(
          key: const ValueKey('top-panel-system-bars'),
          value: SystemUiOverlayStyle(
            statusBarColor: Colors.transparent,
            systemStatusBarContrastEnforced: false,
            statusBarIconBrightness: darkPanel
                ? Brightness.light
                : Brightness.dark,
            statusBarBrightness: darkPanel ? Brightness.dark : Brightness.light,
          ),
          child: Material(
            key: const ValueKey('top-panel'),
            color: panelColor,
            shape: const RoundedRectangleBorder(
              borderRadius: BorderRadius.vertical(bottom: Radius.circular(32)),
            ),
            clipBehavior: Clip.antiAlias,
            child: SizedBox(
              width: constraints.maxWidth > 640 ? 640 : constraints.maxWidth,
              height: height,
              child: SafeArea(
                bottom: false,
                child: Column(
                  children: [
                    Expanded(child: widget.builder(context, _scroll)),
                    Semantics(
                      label: 'Close settings',
                      hint: 'Swipe up or activate to close',
                      button: true,
                      onTap: () => Navigator.pop(context),
                      child: GestureDetector(
                        key: const ValueKey('top-panel-handle'),
                        behavior: HitTestBehavior.opaque,
                        onVerticalDragStart: (_) => _drag.value = (0, true),
                        onVerticalDragUpdate: (d) => _drag.value = (
                          (_drag.value.$1 + d.delta.dy)
                              .clamp(-height, 0.0)
                              .toDouble(),
                          true,
                        ),
                        onVerticalDragCancel: () => _drag.value = (0, false),
                        onVerticalDragEnd: (d) {
                          if (_drag.value.$1 < -48 ||
                              (d.primaryVelocity ?? 0) < -250) {
                            Navigator.pop(context);
                          } else {
                            _drag.value = (0, false);
                          }
                        },
                        child: SizedBox(
                          height: 48,
                          width: double.infinity,
                          child: Center(
                            child: Container(
                              width: 36,
                              height: 4,
                              decoration: BoxDecoration(
                                color: Theme.of(context)
                                    .colorScheme
                                    .onSurfaceVariant,
                                borderRadius: BorderRadius.circular(2),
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
          ),
        );
        return ValueListenableBuilder<(double, bool)>(
          valueListenable: _drag,
          child: content,
          builder: (context, value, child) => AnimatedContainer(
            duration: value.$2
                ? Duration.zero
                : AppMotion.duration(context, AppMotion.touch),
            curve: AppMotion.settle,
            transform: Matrix4.translationValues(0, value.$1, 0),
            child: child,
          ),
        );
      },
    ),
  );
}
