import '../../onboarding/onboarding.dart';

import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';

import '../../../app/motion.dart';
import '../data/ledger_repository.dart';
import '../data/database.dart' show Wallet;
import '../domain/ledger.dart';

Future<bool?> showEntryDetailsOverlay({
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
        Row(
          children: [
            Expanded(
              child: Semantics(
                namesRoute: true,
                child: Text(
                  'Category (optional)',
                  style: theme.textTheme.titleMedium,
                ),
              ),
            ),
            IconButton(
              tooltip: 'Edit tags',
              onPressed: () => Navigator.pop(context, true),
              icon: const Icon(Icons.edit_outlined),
            ),
          ],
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

Future<bool?> showWalletPickerOverlay({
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
        Row(
          children: [
            Expanded(
              child: Semantics(
                namesRoute: true,
                child: Text(title, style: theme.textTheme.titleMedium),
              ),
            ),
            IconButton(
              tooltip: 'Edit wallets',
              onPressed: () => Navigator.pop(context, true),
              icon: const Icon(Icons.edit_outlined),
            ),
          ],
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

/// Geometric marks share an exact center; no font baseline offsets.
class TransactionTypeSymbol extends StatelessWidget {
  const TransactionTypeSymbol({
    super.key,
    required this.kind,
    this.size = 28,
    this.color,
  });
  final EntryKind kind;
  final double size;
  final Color? color;
  @override
  Widget build(BuildContext context) => SizedBox.square(
    dimension: size,
    child: CustomPaint(
      painter: _TypeSymbolPainter(
        kind,
        color ??
            IconTheme.of(context).color ??
            Theme.of(context).colorScheme.onSurface,
      ),
    ),
  );
}

class _TypeSymbolPainter extends CustomPainter {
  const _TypeSymbolPainter(this.kind, this.color);
  final EntryKind kind;
  final Color color;
  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()
      ..color = color
      ..strokeWidth = size.shortestSide * .09
      ..strokeCap = StrokeCap.round;
    final cx = size.width / 2, cy = size.height / 2;
    final half = size.shortestSide * .26;
    if (kind == EntryKind.transfer) {
      final gap = size.shortestSide * .13;
      for (final y in [cy - gap, cy + gap]) {
        canvas.drawLine(Offset(cx - half, y), Offset(cx + half, y), paint);
      }
    } else {
      canvas.drawLine(Offset(cx - half, cy), Offset(cx + half, cy), paint);
      if (kind == EntryKind.income) {
        canvas.drawLine(Offset(cx, cy - half), Offset(cx, cy + half), paint);
      }
    }
  }

  @override
  bool shouldRepaint(_TypeSymbolPainter old) =>
      old.kind != kind || old.color != color;
}

Future<bool?> showEntryTypeOverlay({
  required BuildContext context,
  required Rect anchor,
  required Color accent,
  required EntryKind kind,
  required List<Wallet> wallets,
  required String? sourceId,
  required String? destinationId,
  required ValueChanged<EntryKind> onKind,
  required ValueChanged<String> onSource,
  required ValueChanged<String?> onDestination,
}) => _showEntryChoiceOverlay(
  context: context,
  anchor: anchor,
  accent: accent,
  panelKey: 'entry-type-panel',
  closeKey: 'close-entry-type',
  closeLabel: 'Close type',
  sourceBuilder: () => TransactionTypeSymbol(
    kind: kind,
    color: Theme.of(context).colorScheme.onSurface,
  ),
  contentBuilder: (context, update) {
    final theme = Theme.of(context);
    Widget walletGroup({required bool source}) {
      final options = wallets.where((w) => source || w.id != sourceId).toList();
      final selected = source ? sourceId : destinationId;
      return Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            source ? 'From wallet' : 'To wallet',
            style: theme.textTheme.titleSmall,
          ),
          const SizedBox(height: 6),
          if (!source && destinationId == null && options.isNotEmpty)
            const Padding(
              padding: EdgeInsets.only(bottom: 6),
              child: Text('Choose where the money goes'),
            ),
          if (options.isEmpty)
            Text(
              source
                  ? 'Add a wallet in Settings.'
                  : 'Add another wallet in Settings to transfer.',
            ),
          Wrap(
            spacing: 8,
            runSpacing: 4,
            children: [
              for (final wallet in options)
                ChoiceChip(
                  key: ValueKey('${source ? 'from' : 'to'}-${wallet.id}'),
                  materialTapTargetSize: MaterialTapTargetSize.padded,
                  label: Text(wallet.name),
                  selected: selected == wallet.id,
                  onSelected: (_) {
                    if (selected == wallet.id) return;
                    update(() {
                      if (source) {
                        sourceId = wallet.id;
                        if (destinationId == sourceId) destinationId = null;
                      } else {
                        destinationId = wallet.id;
                      }
                    });
                    if (source) {
                      onSource(wallet.id);
                      onDestination(destinationId);
                    } else {
                      onDestination(wallet.id);
                    }
                  },
                ),
            ],
          ),
        ],
      );
    }

    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Semantics(
          namesRoute: true,
          child: Text('Transaction type', style: theme.textTheme.titleMedium),
        ),
        const SizedBox(height: 12),
        Wrap(
          spacing: 8,
          runSpacing: 4,
          children: [
            for (final item in EntryKind.values)
              ChoiceChip(
                key: ValueKey('type-${item.name}'),
                materialTapTargetSize: MaterialTapTargetSize.padded,
                showCheckmark: false,
                avatar: TransactionTypeSymbol(kind: item, size: 20),
                label: Text(
                  '${item.name[0].toUpperCase()}${item.name.substring(1)}',
                ),
                selected: kind == item,
                onSelected: (_) {
                  if (kind == item) return;
                  update(() => kind = item);
                  onKind(item);
                },
              ),
          ],
        ),
        if (kind == EntryKind.transfer) ...[
          const SizedBox(height: 16),
          const Text('Move money between your wallets.'),
          const SizedBox(height: 12),
          walletGroup(source: true),
          const SizedBox(height: 12),
          walletGroup(source: false),
        ],
      ],
    );
  },
);

/// A modal route blocks taps through the visible keypad and owns Back/focus.
Future<bool?> _showEntryChoiceOverlay({
  required BuildContext context,
  required Rect anchor,
  required Color accent,
  required String closeLabel,
  required String panelKey,
  required String closeKey,
  IconData? sourceIcon,
  Widget Function()? sourceBuilder,
  required Widget Function(BuildContext, StateSetter) contentBuilder,
}) async {
  final reduced = AppMotion.reduced(context);
  final theme = Theme.of(context);
  return showGeneralDialog<bool>(
    context: context,
    barrierDismissible: true,
    barrierLabel: closeLabel,
    barrierColor: Colors.black.withValues(alpha: 0.28),
    transitionDuration: reduced ? Duration.zero : AppMotion.open,
    pageBuilder: (routeContext, animation, secondary) {
      return Theme(
        data: theme,
        child: StatefulBuilder(
          builder: (context, update) {
            final screen = MediaQuery.sizeOf(context);
            final safeTop = MediaQuery.paddingOf(context).top + 12;
            final width = math.min(360.0, math.max(1.0, screen.width - 32));
            final left = (anchor.right - width).clamp(
              16.0,
              math.max(16.0, screen.width - width - 16),
            );
            final right = screen.width - left - width;
            final originX = ((anchor.center.dx - left) / width * 2 - 1).clamp(
              -1.0,
              1.0,
            );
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
                          alignment: Alignment(originX, below ? -1 : 1),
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
                  child: WalkthroughTarget(
                    id: closeKey,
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
                            child: SizedBox.square(
                              dimension: 28,
                              child: Center(
                                child: t < .5
                                    ? Opacity(
                                        opacity: 1 - t * 2,
                                        child:
                                            sourceBuilder?.call() ??
                                            Icon(sourceIcon, size: 25),
                                      )
                                    : Opacity(
                                        opacity: (t - .5) * 2,
                                        child: const Icon(
                                          Icons.close,
                                          size: 25,
                                        ),
                                      ),
                              ),
                            ),
                          );
                        },
                      ),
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
