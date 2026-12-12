import 'package:material_ui/material_ui.dart';
import 'package:flutter/semantics.dart' show CustomSemanticsAction;

import '../../../app/motion.dart';
import '../../../core/money.dart';
import '../data/database.dart';

/// Swiping reveals explicit actions. A gesture alone never deletes a record.
class TransactionRow extends StatefulWidget {
  const TransactionRow({
    super.key,
    required this.entry,
    required this.wallet,
    required this.onEdit,
    required this.onDetails,
    required this.onDelete,
  });
  final Entry entry;
  final String wallet;
  final VoidCallback onEdit, onDetails;
  final Future<void> Function() onDelete;
  @override
  State<TransactionRow> createState() => _TransactionRowState();
}

class _TransactionRowState extends State<TransactionRow> {
  bool _actions = false;
  bool _deleting = false;
  @override
  Widget build(BuildContext context) {
    final e = widget.entry;
    final date = DateTime.fromMillisecondsSinceEpoch(e.occurredAt);
    final colors = Theme.of(context).colorScheme;
    final expense = e.kind == 'expense';
    final icon = switch (e.kind) {
      'income' => Icons.south_west_rounded,
      'transfer' => Icons.swap_horiz_rounded,
      _ => Icons.north_east_rounded,
    };
    final amount =
        '${expense
            ? '−'
            : e.kind == 'income'
            ? '+'
            : ''}${Money.format(e.amount)}';
    final time =
        '${date.hour.toString().padLeft(2, '0')}:${date.minute.toString().padLeft(2, '0')}';
    final day = '${date.day}/${date.month}/${date.year}';
    final surface = colors.surface;
    Widget swipeBackground(Alignment alignment, IconData icon, String label) =>
        Container(
          padding: const EdgeInsets.symmetric(horizontal: 20),
          alignment: alignment,
          decoration: BoxDecoration(
            color: colors.secondaryContainer,
            borderRadius: BorderRadius.circular(18),
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [Icon(icon), const SizedBox(width: 8), Text(label)],
          ),
        );
    return Focus(
      onFocusChange: (focused) {
        if (focused && !_actions) setState(() => _actions = true);
      },
      child: Semantics(
        hint: 'Swipe right to edit. Swipe left for transaction actions.',
        customSemanticsActions: {
          const CustomSemanticsAction(label: 'Edit transaction'): widget.onEdit,
          const CustomSemanticsAction(label: 'Transaction actions'): () =>
              setState(() => _actions = !_actions),
        },
        child: Column(
          children: [
            Dismissible(
              key: ValueKey('swipe-${e.id}'),
              direction: _deleting
                  ? DismissDirection.none
                  : DismissDirection.horizontal,
              resizeDuration: null,
              movementDuration: AppMotion.duration(
                context,
                const Duration(milliseconds: 180),
              ),
              dismissThresholds: const {
                DismissDirection.startToEnd: 0.35,
                DismissDirection.endToStart: 0.25,
              },
              background: swipeBackground(
                Alignment.centerLeft,
                Icons.edit_outlined,
                'Edit',
              ),
              secondaryBackground: swipeBackground(
                Alignment.centerRight,
                Icons.more_horiz,
                'Actions',
              ),
              confirmDismiss: (direction) async {
                // Always return the row; financial actions have their own lifecycle.
                if (direction == DismissDirection.startToEnd) {
                  widget.onEdit();
                } else {
                  setState(() => _actions = true);
                }
                return false;
              },
              child: GestureDetector(
                onLongPress: () => setState(() => _actions = !_actions),
                child: Material(
                  color: surface,
                  borderRadius: BorderRadius.circular(18),
                  child: Padding(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 12,
                      vertical: 16,
                    ),
                    child: LayoutBuilder(
                      builder: (_, constraints) {
                        final narrow =
                            constraints.maxWidth < 270 ||
                            MediaQuery.textScalerOf(context).scale(16) > 23 ||
                            amount.length > 16;
                        final amountBlock = Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              amount,
                              style: TextStyle(
                                fontSize: 25,
                                fontWeight: FontWeight.w800,
                                color: expense
                                    ? colors.onSurface
                                    : colors.primary,
                              ),
                            ),
                            const SizedBox(height: 5),
                            DefaultTextStyle(
                              style: Theme.of(context).textTheme.bodySmall!
                                  .copyWith(
                                    fontSize: 13,
                                    color: colors.onSurfaceVariant,
                                  ),
                              child: Wrap(
                                spacing: 4,
                                children: [
                                  Text(widget.wallet),
                                  const Text('·'),
                                  Text(e.title),
                                ],
                              ),
                            ),
                          ],
                        );
                        final metadata = Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Column(
                              crossAxisAlignment: CrossAxisAlignment.end,
                              children: [
                                Text(
                                  day,
                                  style: const TextStyle(
                                    fontSize: 12,
                                    fontWeight: FontWeight.w600,
                                  ),
                                ),
                                Text(
                                  time,
                                  style: TextStyle(
                                    fontSize: 12,
                                    color: colors.onSurfaceVariant,
                                  ),
                                ),
                              ],
                            ),
                            const SizedBox(width: 12),
                            Tooltip(
                              message: e.kind,
                              child: Icon(
                                icon,
                                size: 24,
                                semanticLabel: e.kind,
                              ),
                            ),
                          ],
                        );
                        return narrow
                            ? Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  amountBlock,
                                  const SizedBox(height: 12),
                                  Align(
                                    alignment: Alignment.centerRight,
                                    child: metadata,
                                  ),
                                ],
                              )
                            : Row(
                                children: [
                                  Expanded(child: amountBlock),
                                  const SizedBox(width: 16),
                                  metadata,
                                ],
                              );
                      },
                    ),
                  ),
                ),
              ),
            ),
            if (_actions)
              Padding(
                padding: const EdgeInsets.symmetric(vertical: 8),
                child: Wrap(
                  spacing: 12,
                  runSpacing: 8,
                  children: [
                    TextButton.icon(
                      style: TextButton.styleFrom(
                        minimumSize: const Size(48, 48),
                      ),
                      onPressed: widget.onEdit,
                      icon: const Icon(Icons.edit_outlined),
                      label: const Text('Edit'),
                    ),
                    TextButton.icon(
                      style: TextButton.styleFrom(
                        minimumSize: const Size(48, 48),
                      ),
                      onPressed: widget.onDetails,
                      icon: const Icon(Icons.receipt_long_outlined),
                      label: const Text('Details'),
                    ),
                    TextButton.icon(
                      style: TextButton.styleFrom(
                        minimumSize: const Size(48, 48),
                      ),
                      onPressed: _deleting
                          ? null
                          : () async {
                              setState(() => _deleting = true);
                              try {
                                await widget.onDelete();
                              } finally {
                                if (mounted) setState(() => _deleting = false);
                              }
                            },
                      icon: const Icon(Icons.delete_outline),
                      label: const Text('Delete'),
                    ),
                    IconButton(
                      tooltip: 'Hide actions',
                      onPressed: () => setState(() => _actions = false),
                      icon: const Icon(Icons.close),
                    ),
                  ],
                ),
              ),
            const Divider(height: 1),
          ],
        ),
      ),
    );
  }
}
