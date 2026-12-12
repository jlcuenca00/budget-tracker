import 'package:material_ui/material_ui.dart';

import 'soft_key_surface.dart';

/// One Material surface owns the key's fill, shape, ink and interaction states.
class ConfirmKey extends StatelessWidget {
  const ConfirmKey({
    super.key,
    required this.label,
    required this.background,
    required this.foreground,
    required this.saving,
    required this.onPressed,
    this.statesController,
    this.focusNode,
    this.onReleaseComplete,
  });

  final String label;
  final Color background;
  final Color foreground;
  final bool saving;
  final VoidCallback? onPressed;
  final WidgetStatesController? statesController;
  final FocusNode? focusNode;
  final VoidCallback? onReleaseComplete;

  @override
  Widget build(BuildContext context) {
    return Tooltip(
      message: label,
      child: SoftKeySurface(
        buttonKey: const ValueKey('keypad-save'),
        statesController: statesController,
        focusNode: focusNode,
        onReleaseComplete: onReleaseComplete,
        background: background,
        foreground: foreground,
        saving: saving,
        onPressed: onPressed,
        child: saving
            ? Semantics(
                label: 'Saving',
                liveRegion: true,
                child: SizedBox(
                  width: 22,
                  height: 22,
                  child: CircularProgressIndicator(
                    strokeWidth: 2,
                    color: foreground,
                  ),
                ),
              )
            : Icon(Icons.check_rounded, size: 32, semanticLabel: label),
      ),
    );
  }
}
