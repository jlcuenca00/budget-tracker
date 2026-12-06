import 'package:material_ui/material_ui.dart';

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
  });

  final String label;
  final Color background;
  final Color foreground;
  final bool saving;
  final VoidCallback? onPressed;
  final WidgetStatesController? statesController;
  final FocusNode? focusNode;
  static const shape = StadiumBorder();

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Tooltip(
      message: label,
      child: FilledButton(
        key: const ValueKey('keypad-save'),
        statesController: statesController,
        focusNode: focusNode,
        clipBehavior: Clip.antiAlias,
        style: ButtonStyle(
          shape: const WidgetStatePropertyAll(shape),
          minimumSize: const WidgetStatePropertyAll(Size(48, 48)),
          padding: const WidgetStatePropertyAll(EdgeInsets.zero),
          visualDensity: VisualDensity.standard,
          tapTargetSize: MaterialTapTargetSize.padded,
          enableFeedback: false,
          animationDuration: MediaQuery.disableAnimationsOf(context)
              ? Duration.zero
              : const Duration(milliseconds: 120),
          backgroundColor: WidgetStateProperty.resolveWith((states) {
            if (saving) return background;
            if (states.contains(WidgetState.pressed)) {
              return Color.alphaBlend(
                foreground.withValues(alpha: 0.08),
                background,
              );
            }
            return states.contains(WidgetState.disabled)
                ? scheme.surfaceContainerHighest
                : background;
          }),
          foregroundColor: WidgetStateProperty.resolveWith(
            (states) => !saving && states.contains(WidgetState.disabled)
                ? scheme.onSurfaceVariant.withValues(alpha: 0.55)
                : foreground,
          ),
          overlayColor: WidgetStateProperty.resolveWith((states) {
            if (states.contains(WidgetState.disabled)) {
              return Colors.transparent;
            }
            if (states.contains(WidgetState.pressed)) {
              return foreground.withValues(alpha: 0.12);
            }
            if (states.contains(WidgetState.focused)) {
              return foreground.withValues(alpha: 0.08);
            }
            if (states.contains(WidgetState.hovered)) {
              return foreground.withValues(alpha: 0.04);
            }
            return Colors.transparent;
          }),
          side: WidgetStateProperty.resolveWith(
            (states) =>
                states.contains(WidgetState.focused) &&
                    !states.contains(WidgetState.disabled)
                ? BorderSide(color: foreground, width: 2)
                : BorderSide.none,
          ),
        ),
        onPressed: saving ? null : onPressed,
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
