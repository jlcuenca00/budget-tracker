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
    final amount = Money.formatBalance(e.amount.abs());
    final time =
        '${date.hour.toString().padLeft(2, '0')}:${date.minute.toString().padLeft(2, '0')}';
    const months = [
      'Jan',
      'Feb',
      'Mar',
      'Apr',
      'May',
      'Jun',
      'Jul',
      'Aug',
      'Sep',
      'Oct',
      'Nov',
      'Dec',
    ];
    final day =
        '${date.day} ${months[date.month - 1]}${date.year == DateTime.now().year ? '' : ' ${date.year}'}';
    final surface = Colors.transparent;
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
                  child: Padding(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 0,
                      vertical: 22,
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
                              key: ValueKey('transaction-amount-${e.id}'),
                              style: TextStyle(
                                fontSize: 29,
                                fontWeight: FontWeight.w800,
                                color: colors.onSurface,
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
                        final metadata = Wrap(
                          alignment: WrapAlignment.end,
                          crossAxisAlignment: WrapCrossAlignment.center,
                          spacing: 18,
                          runSpacing: 4,
                          children: [
                            Text(
                              '$day $time',
                              textAlign: TextAlign.right,
                              style: TextStyle(
                                fontSize: 12,
                                color: colors.onSurfaceVariant,
                              ),
                            ),
                            Semantics(
                              label: e.kind,
                              child: ExcludeSemantics(
                                child: e.kind == 'transfer'
                                    ? const Icon(
                                        Icons.swap_horiz_rounded,
                                        size: 24,
                                      )
                                    : Text(
                                        e.kind == 'income' ? '+' : '−',
                                        key: ValueKey('kind-${e.id}'),
                                        style: const TextStyle(
                                          fontSize: 28,
                                          fontWeight: FontWeight.w700,
                                        ),
                                      ),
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
                                crossAxisAlignment: CrossAxisAlignment.start,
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
          ],
        ),
      ),
    );
  }
}
