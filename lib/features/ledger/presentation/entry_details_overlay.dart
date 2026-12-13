import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';

import '../../../app/motion.dart';
import '../data/ledger_repository.dart';
import '../data/database.dart' show Wallet;

Future<void> showEntryDetailsOverlay({
  required BuildContext context,
  required Rect anchor,
  required LedgerSnapshot data,
  required String kind,
  required String? category,
  required Color accent,
  required void Function(String?) onCategory,
}) => _showEntryChoiceOverlay(
  context: context,
  anchor: anchor,
  accent: accent,
  closeLabel: 'Close category',
  panelKey: 'entry-details-panel',
  closeKey: 'close-entry-details',
  sourceIcon: Icons.sell_outlined,
  contentBuilder: (context, update) {
    final theme = Theme.of(context);
    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Semantics(
          namesRoute: true,
          child: Text(
            'Category (optional)',
            style: theme.textTheme.titleMedium,
          ),
        ),
        const SizedBox(height: 16),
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
                materialTapTargetSize: MaterialTapTargetSize.padded,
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
    );
  },
);

Future<void> showWalletPickerOverlay({
  required BuildContext context,
  required Rect anchor,
  required List<Wallet> wallets,
  required String? selectedId,
  required Color accent,
  required String title,
  required ValueChanged<String> onSelected,
}) => _showEntryChoiceOverlay(
  context: context,
  anchor: anchor,
  accent: accent,
  closeLabel: 'Close wallets',
  panelKey: 'wallet-picker-panel',
  closeKey: 'close-wallet-picker',
  sourceIcon: Icons.account_balance_wallet_outlined,
  contentBuilder: (context, update) {
    final theme = Theme.of(context);
    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Semantics(
          namesRoute: true,
          child: Text(title, style: theme.textTheme.titleMedium),
        ),
        const SizedBox(height: 12),
        if (wallets.isEmpty) const Text('Add a wallet in Settings to start.'),
        for (final wallet in wallets)
          Padding(
            padding: const EdgeInsets.only(bottom: 4),
            child: Semantics(
              selected: selectedId == wallet.id,
              child: Ink(
                decoration: BoxDecoration(
                  color: selectedId == wallet.id
                      ? theme.colorScheme.primaryContainer
                      : Colors.transparent,
                  borderRadius: BorderRadius.circular(16),
                ),
                child: InkWell(
                  key: ValueKey('pay-${wallet.id}'),
                  borderRadius: BorderRadius.circular(16),
                  onTap: () {
                    if (selectedId == wallet.id) return;
                    update(() => selectedId = wallet.id);
                    onSelected(wallet.id);
                  },
                  child: ConstrainedBox(
                    constraints: const BoxConstraints(minHeight: 56),
                    child: Padding(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 12,
                        vertical: 12,
                      ),
                      child: Row(
                        children: [
                          const Icon(
                            Icons.account_balance_wallet_outlined,
                            size: 22,
                          ),
                          const SizedBox(width: 12),
                          Expanded(child: Text(wallet.name)),
                          const SizedBox(width: 12),
                          SizedBox(
                            width: 24,
                            child: selectedId == wallet.id
                                ? const Icon(Icons.check_rounded)
                                : null,
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
              ),
            ),
          ),
      ],
    );
  },
);

/// A modal route blocks taps through the visible keypad and owns Back/focus.
Future<void> _showEntryChoiceOverlay({
  required BuildContext context,
  required Rect anchor,
  required Color accent,
  required String closeLabel,
  required String panelKey,
  required String closeKey,
  required IconData sourceIcon,
  required Widget Function(BuildContext, StateSetter) contentBuilder,
}) async {
  final reduced = AppMotion.reduced(context);
  final theme = Theme.of(context);
  await showGeneralDialog<void>(
    context: context,
    barrierDismissible: true,
    barrierLabel: closeLabel,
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
              key: ValueKey(panelKey),
              color: theme.colorScheme.surfaceContainerLow,
              elevation: 4,
              borderRadius: BorderRadius.circular(24),
              clipBehavior: Clip.antiAlias,
              child: ConstrainedBox(
                constraints: BoxConstraints(maxHeight: available),
                child: SingleChildScrollView(
                  padding: const EdgeInsets.all(20),
                  child: contentBuilder(context, update),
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
                    key: ValueKey(closeKey),
                    tooltip: closeLabel,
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
                                child: Icon(sourceIcon, size: 25),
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
