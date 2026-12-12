import 'package:flutter_test/flutter_test.dart';
import 'package:money_tracker/features/ledger/domain/insight_stats.dart';

void main() {
  test(
    'current period excludes future days, transfers and adjacent months',
    () {
      final stats = InsightStats(
        [
          InsightRecord('income', 10001, DateTime(2026, 12, 1)),
          InsightRecord('expense', 505, DateTime(2026, 12, 2)),
          InsightRecord('expense', 10, DateTime(2026, 12, 2)),
          InsightRecord('transfer', 9000, DateTime(2026, 12, 2)),
          InsightRecord('expense', 999, DateTime(2026, 11, 30)),
          InsightRecord('expense', 888, DateTime(2026, 12, 4)),
        ],
        DateTime(2026, 12),
        DateTime(2026, 12, 3),
      );
      expect(stats.totalIncome, 10001);
      expect(stats.totalExpense, 515);
      expect(stats.expense, [0, 515, 0]);
      expect(stats.highestDay, 2);
      expect(stats.lowestDay, 1);
    },
  );
  test(
    'historical leap month includes all calendar days, ties select first',
    () {
      final stats = InsightStats(
        [InsightRecord('expense', 200, DateTime(2024, 2, 29))],
        DateTime(2024, 2),
        DateTime(2026, 12, 13),
      );
      expect(stats.expense.length, 29);
      expect(stats.highestDay, 29);
      expect(stats.lowestDay, 1);
      expect(stats.totalExpense, 200);
    },
  );
}
