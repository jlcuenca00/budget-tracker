import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../app/providers.dart';
import '../../../app/widgets/stats_sheet.dart';
import '../../../core/money.dart';
import '../data/ledger_repository.dart';
import '../domain/insight_stats.dart';

Future<void> showInsightsSheet(BuildContext context) => showStatsSheet(
  context,
  name: 'insights',
  builder: (_, controller) => InsightsPanel(controller: controller),
);

class InsightsPanel extends ConsumerStatefulWidget {
  const InsightsPanel({super.key, this.controller});
  final ScrollController? controller;
  @override
  ConsumerState<InsightsPanel> createState() => _InsightsPanelState();
}

class _InsightsPanelState extends ConsumerState<InsightsPanel> {
  DateTime _month = DateTime(DateTime.now().year, DateTime.now().month);
  static const _months = [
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
  @override
  Widget build(BuildContext context) => ref
      .watch(ledgerProvider)
      .when(
        loading: () => const Center(child: CircularProgressIndicator()),
        error: (_, _) => Center(
          child: TextButton(
            onPressed: () => ref.invalidate(ledgerProvider),
            child: const Text('Retry insights'),
          ),
        ),
        data: _content,
      );

  Widget _content(LedgerSnapshot data) {
    final colors = Theme.of(context).colorScheme;
    final stats = InsightStats(
      data.entries.map(
        (e) => InsightRecord(
          e.kind,
          e.amount,
          DateTime.fromMillisecondsSinceEpoch(e.occurredAt),
        ),
      ),
      _month,
      DateTime.now(),
    );
    final balance = data.wallets.fold<int>(
      0,
      (sum, w) => sum + data.balance(w.id),
    );
    final end = DateTime(_month.year, _month.month, stats.expense.length + 1);
    final expenseIds = data.entries
        .where(
          (e) =>
              e.kind == 'expense' &&
              e.occurredAt >= _month.millisecondsSinceEpoch &&
              e.occurredAt < end.millisecondsSinceEpoch,
        )
        .map((e) => e.id)
        .toSet();
    final categories = <String?, int>{};
    for (final item in data.items) {
      if (expenseIds.contains(item.entryId))
        categories.update(
          item.categoryId,
          (v) => v + item.amount,
          ifAbsent: () => item.amount,
        );
    }
    final ranked = categories.entries.toList()
      ..sort((a, b) => b.value.compareTo(a.value));
    return ListView(
      key: const ValueKey('insights-sheet'),
      controller: widget.controller,
      padding: const EdgeInsets.fromLTRB(24, 0, 24, 32),
      children: [
        Text(
          'Insights',
          style: Theme.of(context).textTheme.headlineSmall
              ?.copyWith(fontWeight: FontWeight.w800),
        ),
        const SizedBox(height: 24),
        const Text(
          'TOTAL BALANCE',
          style: TextStyle(fontSize: 12, letterSpacing: 1.2),
        ),
        const SizedBox(height: 8),
        Text(
          Money.formatBalance(balance),
          style: const TextStyle(fontSize: 34, fontWeight: FontWeight.w800),
        ),
        Text(
          'All wallets · current balance',
          style: TextStyle(color: colors.onSurfaceVariant),
        ),
        const SizedBox(height: 24),
        Row(
          children: [
            IconButton(
              tooltip: 'Previous month',
              onPressed: () => setState(
                () => _month = DateTime(_month.year, _month.month - 1),
              ),
              icon: const Icon(Icons.chevron_left),
            ),
            Expanded(
              child: Text(
                '${_months[_month.month - 1]} ${_month.year}',
                textAlign: TextAlign.center,
                style: const TextStyle(fontWeight: FontWeight.w700),
              ),
            ),
            IconButton(
              tooltip: 'Next month',
              onPressed: () => setState(
                () => _month = DateTime(_month.year, _month.month + 1),
              ),
              icon: const Icon(Icons.chevron_right),
            ),
          ],
        ),
        const SizedBox(height: 12),
        LayoutBuilder(
          builder: (_, constraints) {
            final cards = [
              _TrendCard(
                label: 'Income',
                total: stats.totalIncome,
                values: stats.income,
                color: colors.primary,
                background: colors.primaryContainer,
              ),
              _TrendCard(
                label: 'Expenses',
                total: stats.totalExpense,
                values: stats.expense,
                color: colors.tertiary,
                background: colors.tertiaryContainer,
              ),
            ];
            if (constraints.maxWidth < 300 ||
                MediaQuery.textScalerOf(context).scale(16) > 23)
              return Column(
                children: [cards[0], const SizedBox(height: 12), cards[1]],
              );
            return Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Expanded(child: cards[0]),
                const SizedBox(width: 12),
                Expanded(child: cards[1]),
              ],
            );
          },
        ),
        const SizedBox(height: 12),
        if (_month.year == DateTime.now().year &&
            _month.month == DateTime.now().month)
          const Padding(
            padding: EdgeInsets.only(top: 12),
            child: Text('This month · through today'),
          ),
        Text(
          'Daily totals · each graph has its own scale',
          style: TextStyle(fontSize: 12, color: colors.onSurfaceVariant),
        ),
        const SizedBox(height: 24),
        if (stats.totalExpense > 0) ...[
          _extreme(
            'Highest spending day',
            stats.highestDay,
            stats.expense[stats.highestDay - 1],
          ),
          const SizedBox(height: 12),
          _extreme(
            'Lowest spending day',
            stats.lowestDay,
            stats.expense[stats.lowestDay - 1],
          ),
          const SizedBox(height: 8),
          Text(
            'Includes days with no spending; ties show the first day.',
            style: TextStyle(fontSize: 12, color: colors.onSurfaceVariant),
          ),
          const SizedBox(height: 24),
        ],
        const Divider(),
        const SizedBox(height: 20),
        const Text(
          'Where it went',
          style: TextStyle(fontSize: 22, fontWeight: FontWeight.w800),
        ),
        const SizedBox(height: 8),
        const Text('Spending by category · selected month'),
        const SizedBox(height: 20),
        if (ranked.isEmpty)
          const Padding(
            padding: EdgeInsets.symmetric(vertical: 20),
            child: Text(
              'No spending recorded for this period. Your expenses will appear here, even without a category.',
            ),
          ),
        for (final item in ranked)
          Padding(
            padding: const EdgeInsets.only(bottom: 20),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Expanded(
                      child: Text(
                        data.categories
                                .where((c) => c.id == item.key)
                                .firstOrNull
                                ?.name ??
                            'Uncategorized',
                        style: const TextStyle(fontWeight: FontWeight.w700),
                      ),
                    ),
                    const SizedBox(width: 12),
                    Text(
                      '${Money.formatBalance(item.value)} · ${stats.totalExpense == 0 ? 0 : (item.value * 100 / stats.totalExpense).round()}%',
                    ),
                  ],
                ),
                const SizedBox(height: 8),
                LinearProgressIndicator(
                  value: stats.totalExpense == 0
                      ? 0
                      : (item.value / stats.totalExpense)
                            .clamp(0.0, 1.0)
                            .toDouble(),
                  minHeight: 6,
                  borderRadius: BorderRadius.circular(3),
                ),
              ],
            ),
          ),
      ],
    );
  }

  Widget _extreme(String title, int day, int amount) => Wrap(
    alignment: WrapAlignment.spaceBetween,
    spacing: 16,
    runSpacing: 4,
    children: [
      Text('$title · ${_months[_month.month - 1]} $day'),
      Text(
        Money.formatBalance(amount),
        style: const TextStyle(fontWeight: FontWeight.w800),
      ),
    ],
  );
}

class _TrendCard extends StatelessWidget {
  const _TrendCard({
    required this.label,
    required this.total,
    required this.values,
    required this.color,
    required this.background,
  });
  final String label;
  final int total;
  final List<int> values;
  final Color color, background;
  @override
  Widget build(BuildContext context) => Container(
    width: double.infinity,
    decoration: BoxDecoration(
      color: background,
      borderRadius: BorderRadius.circular(24),
    ),
    clipBehavior: Clip.antiAlias,
    child: Stack(
      children: [
        Positioned(
          left: 0,
          right: 0,
          bottom: 0,
          height: 66,
          child: ExcludeSemantics(
            child: CustomPaint(painter: _DailyLine(values, color)),
          ),
        ),
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 18, 16, 78),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(label, style: const TextStyle(fontWeight: FontWeight.w700)),
              const SizedBox(height: 8),
              Text(
                Money.formatBalance(total),
                style: const TextStyle(
                  fontSize: 22,
                  fontWeight: FontWeight.w800,
                ),
              ),
              if (values.every((v) => v == 0))
                const Padding(
                  padding: EdgeInsets.only(top: 6),
                  child: Text('No entries', style: TextStyle(fontSize: 12)),
                ),
            ],
          ),
        ),
      ],
    ),
  );
}

/// Straight segments join actual daily totals; no invented smoothing or values.
class _DailyLine extends CustomPainter {
  _DailyLine(this.values, this.color);
  final List<int> values;
  final Color color;
  @override
  void paint(Canvas canvas, Size size) {
    final maxValue = values.fold<int>(0, (a, b) => a > b ? a : b);
    if (maxValue == 0) return;
    final path = Path();
    for (var i = 0; i < values.length; i++) {
      final x = values.length == 1
          ? size.width / 2
          : 6 + i * (size.width - 12) / (values.length - 1);
      final y = size.height - 6 - values[i] / maxValue * (size.height - 16);
      if (i == 0) {
        path.moveTo(x, y);
      } else {
        path.lineTo(x, y);
      }
    }
    canvas.drawPath(
      path,
      Paint()
        ..color = color.withValues(alpha: 0.55)
        ..style = PaintingStyle.stroke
        ..strokeWidth = 2,
    );
    if (values.length == 1)
      canvas.drawCircle(Offset(size.width / 2, 10), 3, Paint()..color = color);
    final peak = values.indexOf(maxValue);
    final low = values.indexOf(values.reduce((a, b) => a < b ? a : b));
    for (final i in {peak, low}) {
      canvas.drawCircle(
        Offset(
          values.length == 1
              ? size.width / 2
              : 6 + i * (size.width - 12) / (values.length - 1),
          size.height - 6 - values[i] / maxValue * (size.height - 16),
        ),
        3,
        Paint()..color = color,
      );
    }
  }

  @override
  bool shouldRepaint(_DailyLine old) =>
      old.values != values || old.color != color;
}
