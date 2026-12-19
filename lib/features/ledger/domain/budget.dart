import '../../../core/money.dart';

enum BudgetRollover { spread, carry }

/// Civil day arithmetic avoids 23/25-hour local-day differences around DST.
int budgetDay(DateTime date) =>
    DateTime.utc(date.year, date.month, date.day).millisecondsSinceEpoch ~/
    Duration.millisecondsPerDay;
DateTime budgetDate(int day) {
  final d = DateTime.fromMillisecondsSinceEpoch(
    day * Duration.millisecondsPerDay,
    isUtc: true,
  );
  return DateTime(d.year, d.month, d.day);
}

int _floorDivide(int value, int by) =>
    value >= 0 ? value ~/ by : -((-value + by - 1) ~/ by);

class BudgetPlan {
  BudgetPlan({
    required this.id,
    required this.amount,
    required this.start,
    required this.end,
    required this.rollover,
    this.archived = false,
  }) {
    if (id.isEmpty ||
        amount <= 0 ||
        amount > Money.maxMinor ||
        end < start ||
        end - start >= 3660 ||
        start < budgetDay(DateTime(2000)) ||
        end > budgetDay(DateTime(2200, 12, 31))) {
      throw const FormatException(
        'Choose a positive amount and dates within a 10-year period.',
      );
    }
  }
  final String id;
  final int amount, start, end;
  final BudgetRollover rollover;
  final bool archived;
  int get days => end - start + 1;
  BudgetPlan withRollover(BudgetRollover value) => BudgetPlan(
    id: id,
    amount: amount,
    start: start,
    end: end,
    rollover: value,
    archived: archived,
  );
  BudgetPlan archive() => BudgetPlan(
    id: id,
    amount: amount,
    start: start,
    end: end,
    rollover: rollover,
    archived: true,
  );
  Map<String, Object> toJson() => {
    'id': id,
    'amount': amount,
    'start': start,
    'end': end,
    'rollover': rollover.name,
    'archived': archived,
  };
  factory BudgetPlan.fromJson(Map<String, dynamic> json) => BudgetPlan(
    id: json['id'] as String,
    amount: json['amount'] as int,
    start: json['start'] as int,
    end: json['end'] as int,
    rollover: BudgetRollover.values.byName(json['rollover'] as String),
    archived: json['archived'] as bool,
  );
}

class BudgetBook {
  BudgetBook(
    Iterable<BudgetPlan> plans, {
    this.rollover = BudgetRollover.spread,
  }) : plans = List.unmodifiable(
         plans.map((p) => p.archived ? p : p.withRollover(rollover)),
       ) {
    if (this.plans.map((p) => p.id).toSet().length != this.plans.length ||
        this.plans.where((p) => !p.archived).length > 1) {
      throw const FormatException('Invalid budget history.');
    }
  }
  final List<BudgetPlan> plans;
  final BudgetRollover rollover;
  BudgetPlan? get current => plans.where((p) => !p.archived).firstOrNull;
  Map<String, Object> toJson() => {
    'version': 1,
    'rollover': rollover.name,
    'plans': plans.map((p) => p.toJson()).toList(),
  };
  factory BudgetBook.fromJson(Map<String, dynamic> json) {
    if (json['version'] != 1) {
      throw const FormatException('Unsupported budget format.');
    }
    return BudgetBook(
      (json['plans'] as List).map(
        (p) => BudgetPlan.fromJson(p as Map<String, dynamic>),
      ),
      rollover: json['rollover'] == null
          ? BudgetRollover.spread
          : BudgetRollover.values.byName(json['rollover'] as String),
    );
  }
}

class BudgetExpense {
  const BudgetExpense(this.kind, this.amount, this.day);
  final String kind;
  final int amount, day;
}

enum BudgetPillMode { today, newDaily, used }

class BudgetPillPreview {
  const BudgetPillPreview(this.mode, this.amount);
  final BudgetPillMode mode;
  final int amount;
  String get label => switch (mode) {
    BudgetPillMode.today => 'Left today',
    BudgetPillMode.newDaily => 'New daily',
    BudgetPillMode.used => 'Budget used',
  };
}

class BudgetProgress {
  const BudgetProgress({
    required this.plan,
    required this.today,
    required this.spent,
    required this.todaySpent,
    required this.allowance,
    required this.daysLeft,
  });
  final BudgetPlan plan;
  final int today, spent, todaySpent, allowance, daysLeft;
  bool get upcoming => today < plan.start;
  bool get completed => today > plan.end;
  bool get active => !upcoming && !completed && !plan.archived;
  int get remaining => plan.amount - spent;
  int get todayRemaining => allowance - todaySpent;
  int preview(int draftExpense) => todayRemaining - draftExpense;

  BudgetPillPreview pillPreview(int draftExpense) {
    final leftToday = preview(draftExpense);
    if (leftToday > 0) {
      return BudgetPillPreview(BudgetPillMode.today, leftToday);
    }
    final rest = remaining - draftExpense;
    final futureDays = daysLeft - 1;
    if (rest <= 0 || futureDays <= 0) {
      return const BudgetPillPreview(BudgetPillMode.used, 0);
    }
    return BudgetPillPreview(BudgetPillMode.newDaily, rest ~/ futureDays);
  }

  factory BudgetProgress.calculate(
    BudgetPlan plan,
    Iterable<BudgetExpense> entries,
    DateTime now,
  ) {
    final today = budgetDay(now);
    final daily = <int, int>{};
    var spent = 0;
    for (final entry in entries) {
      if (entry.kind != 'expense' ||
          entry.day < plan.start ||
          entry.day > plan.end ||
          entry.day > today) {
        continue;
      }
      if (entry.amount <= 0) {
        throw const FormatException('Invalid expense amount.');
      }
      daily.update(
        entry.day,
        (v) => v + entry.amount,
        ifAbsent: () => entry.amount,
      );
      spent += entry.amount;
    }
    var remaining = plan.amount, carry = 0;
    var base = plan.amount ~/ plan.days;
    var allowance = base;
    final until = today.clamp(plan.start, plan.end);
    for (var day = plan.start; day <= until; day++) {
      final days = plan.end - day + 1;
      allowance = days == 1
          ? remaining
          : plan.rollover == BudgetRollover.spread
          ? _floorDivide(remaining, days)
          : base + carry;
      if (day == today || today < plan.start) break;
      final used = daily[day] ?? 0;
      remaining -= used;
      if (plan.rollover == BudgetRollover.carry) {
        if (used > allowance) {
          base = _floorDivide(remaining, (days - 1).clamp(1, plan.days));
          carry = 0;
        } else {
          carry = allowance - used;
        }
      }
    }
    return BudgetProgress(
      plan: plan,
      today: today,
      spent: spent,
      todaySpent: today >= plan.start && today <= plan.end
          ? daily[today] ?? 0
          : 0,
      allowance: allowance,
      daysLeft: today > plan.end
          ? 0
          : plan.end - (today < plan.start ? plan.start : today) + 1,
    );
  }
}
