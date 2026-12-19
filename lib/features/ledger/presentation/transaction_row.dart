import '../../../core/app_palette.dart';
import '../../../app/currency_scope.dart';

import 'package:material_ui/material_ui.dart';

import 'transaction_swipe.dart';
import '../data/database.dart';

/// Swipe right to edit, left to delete with repository-backed Undo.
class TransactionRow extends StatelessWidget {
  const TransactionRow({
    super.key,
    required this.entry,
    required this.wallet,
    this.tag,
    this.minHeight = 56,
    this.contentInset = 0,
    required this.onEdit,
    required this.onDetails,
    required this.onDelete,
    this.onThreshold,
  });
  final Entry entry;
  final String wallet;
  final String? tag;
  final double minHeight, contentInset;
  final VoidCallback onEdit, onDetails;
  final Future<bool> Function() onDelete;
  final VoidCallback? onThreshold;
  @override
  Widget build(BuildContext context) {
    final e = entry;
    final date = DateTime.fromMillisecondsSinceEpoch(e.occurredAt);
    final colors = Theme.of(context).colorScheme;
    final amount = CurrencyScope.of(context).formatBalance(e.amount.abs());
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
    final panel = TransactionSwipeSurface.of(context);
    final dark = Theme.of(context).brightness == Brightness.dark;
    final surface = panel;
    final amountColor = e.kind == 'income'
        ? Color((dark ? AppPalette.dark : AppPalette.light).income)
        : e.kind == 'expense'
        ? Color((dark ? AppPalette.dark : AppPalette.light).expense)
        : colors.onSurface;
    return TransactionSwipe(
      id: e.id,
      surfaceColor: surface,
      onEdit: onEdit,
      onDetails: onDetails,
      onDelete: onDelete,
      onThreshold: onThreshold,
      child: Semantics(
        label: e.kind,
        child: Material(
          key: ValueKey('transaction-content-${e.id}'),
          type: MaterialType.transparency,
          child: ConstrainedBox(
            constraints: BoxConstraints(minHeight: minHeight),
            child: Padding(
              padding: EdgeInsets.symmetric(
                vertical: 6,
                horizontal: contentInset,
              ),
              child: LayoutBuilder(
                builder: (_, constraints) {
                  final title = e.title.trim();
                  final details = <String>[];
                  for (final value in [
                    wallet,
                    tag ?? '',
                    if (!{
                      'expense',
                      'income',
                      'transfer',
                    }.contains(title.toLowerCase()))
                      title,
                  ]) {
                    if (value.trim().isNotEmpty &&
                        !details.any(
                          (v) => v.toLowerCase() == value.trim().toLowerCase(),
                        )) {
                      details.add(value.trim());
                    }
                  }
                  final detailText = details.join(' · ');
                  final amountText = Text(
                    amount,
                    key: ValueKey('transaction-amount-${e.id}'),
                    style: TextStyle(
                      fontSize: 28,
                      height: 1.15,
                      fontWeight: FontWeight.w800,
                      color: amountColor,
                    ),
                  );
                  final large =
                      constraints.maxWidth < 270 ||
                      MediaQuery.textScalerOf(context).scale(16) > 23 ||
                      amount.length > 9;
                  final metadata = Column(
                    mainAxisSize: MainAxisSize.min,
                    crossAxisAlignment: CrossAxisAlignment.end,
                    children: [
                      Text(
                        '$day $time',
                        textAlign: TextAlign.right,
                        style: TextStyle(
                          fontSize: 12,
                          height: 1.2,
                          color: colors.onSurfaceVariant,
                        ),
                      ),
                      const SizedBox(height: 2),
                      Tooltip(
                        message: detailText,
                        child: Text(
                          detailText,
                          key: ValueKey('transaction-details-${e.id}'),
                          textAlign: TextAlign.right,
                          maxLines: large ? null : 1,
                          overflow: large ? null : TextOverflow.ellipsis,
                          style: TextStyle(
                            fontSize: 12,
                            height: 1.2,
                            color: colors.onSurfaceVariant,
                          ),
                        ),
                      ),
                    ],
                  );
                  if (large) {
                    return Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        Row(
                          children: [
                            Expanded(child: amountText),
                            const SizedBox(width: 12),
                          ],
                        ),
                        const SizedBox(height: 6),
                        metadata,
                      ],
                    );
                  }
                  return Row(
                    children: [
                      Expanded(flex: 5, child: amountText),
                      const SizedBox(width: 12),
                      Expanded(flex: 7, child: metadata),
                    ],
                  );
                },
              ),
            ),
          ),
        ),
      ),
    );
  }
}
