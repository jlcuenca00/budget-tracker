/// Integer-centavo daily series. Transfers never become income or spending.
class InsightRecord {
  const InsightRecord(this.kind, this.amount, this.date);
  final String kind;
  final int amount;
  final DateTime date;
}

class InsightStats {
  InsightStats(Iterable<InsightRecord> records, DateTime month, DateTime now)
    : month = DateTime(month.year, month.month) {
    final days = month.year == now.year && month.month == now.month
        ? now.day
        : DateTime(month.year, month.month + 1, 0).day;
    income = List.filled(days, 0);
    expense = List.filled(days, 0);
    final end = DateTime(month.year, month.month, days + 1);
    for (final record in records) {
      final date = record.date.toLocal();
      if (date.isBefore(this.month) || !date.isBefore(end)) continue;
      if (record.kind == 'income') income[date.day - 1] += record.amount;
      if (record.kind == 'expense') expense[date.day - 1] += record.amount;
    }
  }
  final DateTime month;
  late final List<int> income;
  late final List<int> expense;
  int get totalIncome => income.fold(0, (a, b) => a + b);
  int get totalExpense => expense.fold(0, (a, b) => a + b);
  int get highestDay => _extreme(high: true);
  int get lowestDay => _extreme(high: false);
  int _extreme({required bool high}) {
    var index = 0;
    for (var i = 1; i < expense.length; i++) {
      if (high ? expense[i] > expense[index] : expense[i] < expense[index]) {
        index = i;
      }
    }
    return index + 1;
  }
}
