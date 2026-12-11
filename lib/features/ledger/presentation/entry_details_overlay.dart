import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';

import '../../../app/motion.dart';
import '../data/ledger_repository.dart';

/// A modal route blocks taps through the visible keypad and owns Back/focus.
Future<void> showEntryDetailsOverlay({
  required BuildContext context,
  required Rect anchor,
  required LedgerSnapshot data,
  required String kind,
  required String? wallet,
  required String? category,
  required Color accent,
  required void Function(String) onWallet,
  required void Function(String?) onCategory,
}) async {
  final reduced = AppMotion.reduced(context);
  final theme = Theme.of(context);
  await showGeneralDialog<void>(
    context: context,
    barrierDismissible: true,
    barrierLabel: 'Close wallet and category',
    barrierColor: Colors.black.withValues(alpha: 0.12),
    transitionDuration: reduced ? Duration.zero : AppMotion.open,
    pageBuilder: (routeContext, animation, secondary) {
      return Theme(
        data: theme,
        child: StatefulBuilder(
          builder: (context, update) {
            final screen = MediaQuery.sizeOf(context);
            final safeTop = MediaQuery.paddingOf(context).top + 12;
            final right = (screen.width - anchor.right).clamp(
              12.0,
              screen.width - 60,
            );
            final width = math.min(360.0, screen.width - right - 16);
            final roomAbove = anchor.top - 10 - safeTop;
            // A scrolled/large-text entry may put the tag near the top edge.
            final below = roomAbove < 160;
            final top = math.max(safeTop, anchor.bottom + 10);
            final available = math.max(
              48.0,
              below
                  ? screen.height -
                        MediaQuery.paddingOf(context).bottom -
                        top -
                        16
                  : roomAbove,
            );
            final curve = animation.drive(CurveTween(curve: AppMotion.enter));
            final panel = Material(
              key: const ValueKey('entry-details-panel'),
              color: theme.colorScheme.surfaceContainerLow,
              elevation: 4,
              borderRadius: BorderRadius.circular(24),
              clipBehavior: Clip.antiAlias,
              child: ConstrainedBox(
                constraints: BoxConstraints(maxHeight: available),
                child: SingleChildScrollView(
                  padding: const EdgeInsets.all(20),
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Semantics(
                        namesRoute: true,
                        child: Text(
                          'Wallet & category',
                          style: theme.textTheme.titleMedium,
                        ),
                      ),
                      const SizedBox(height: 16),
                      const Text('Wallet'),
                      const SizedBox(height: 8),
                      Wrap(
                        spacing: 8,
                        runSpacing: 8,
                        children: [
                          for (final item in data.activeWallets)
                            ChoiceChip(
                              key: ValueKey('pay-${item.id}'),
                              materialTapTargetSize:
                                  MaterialTapTargetSize.padded,
                              label: Text(item.name),
                              selected: wallet == item.id,
                              onSelected: (_) {
                                update(() => wallet = item.id);
                                onWallet(item.id);
                              },
                            ),
                        ],
                      ),
                      const SizedBox(height: 16),
                      const Text('Category (optional)'),
                      const SizedBox(height: 8),
                      Wrap(
                        spacing: 8,
                        runSpacing: 8,
                        children: [
                          ChoiceChip(
                            label: const Text('No category'),
                            materialTapTargetSize: MaterialTapTargetSize.padded,
                            selected: category == null,
                            onSelected: (_) {
                              update(() => category = null);
                              onCategory(null);
                            },
                          ),
                          for (final item in data.activeCategories.where(
                            (c) => c.kind == kind,
                          ))
                            ChoiceChip(
                              key: ValueKey('pick-${item.id}'),
                              materialTapTargetSize:
                                  MaterialTapTargetSize.padded,
                              label: Text(item.name),
                              selected: category == item.id,
                              onSelected: (_) {
                                update(() => category = item.id);
                                onCategory(item.id);
                              },
                            ),
                        ],
                      ),
                    ],
                  ),
                ),
              ),
            );
            return Stack(
              children: [
                Positioned(
                  right: right,
                  top: below ? top : null,
                  bottom: below ? null : screen.height - anchor.top + 10,
                  width: width,
                  child: reduced
                      ? panel
                      : ScaleTransition(
                          alignment: below
                              ? Alignment.topRight
                              : Alignment.bottomRight,
                          scale: Tween<double>(
                            begin: 0.08,
                            end: 1,
                          ).animate(curve),
                          child: FadeTransition(opacity: curve, child: panel),
                        ),
                ),
                Positioned(
                  left: anchor.left,
                  top: anchor.top,
                  width: anchor.width,
                  height: anchor.height,
                  child: IconButton.filled(
                    key: const ValueKey('close-entry-details'),
                    tooltip: 'Close wallet & category',
                    autofocus: true,
                    style: IconButton.styleFrom(
                      backgroundColor: accent,
                      foregroundColor: theme.colorScheme.onSurface,
                      shape: const CircleBorder(),
                    ),
                    onPressed: () => Navigator.of(routeContext).pop(),
                    icon: AnimatedBuilder(
                      animation: animation,
                      builder: (context, _) {
                        final t = reduced
                            ? 1.0
                            : AppMotion.enter.transform(animation.value);
                        return Transform.rotate(
                          angle: t * math.pi / 2,
                          child: Stack(
                            alignment: Alignment.center,
                            children: [
                              Opacity(
                                opacity: 1 - t,
                                child: const Icon(
                                  Icons.sell_outlined,
                                  size: 25,
                                ),
                              ),
                              Opacity(
                                opacity: t,
                                child: const Icon(Icons.close, size: 25),
                              ),
                            ],
                          ),
                        );
                      },
                    ),
                  ),
                ),
              ],
            );
          },
        ),
      );
    },
    transitionBuilder: (context, animation, secondary, child) => child,
  );
}
