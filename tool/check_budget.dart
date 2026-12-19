import 'dart:io' show stdout;

import 'package:money_tracker/core/budget_fill.dart';

import 'dart:convert';

import 'package:money_tracker/features/ledger/domain/budget.dart';
import 'package:money_tracker/core/money.dart';

void check(bool condition, String message) {
  if (!condition) throw StateError(message);
}

void rejects(void Function() action) {
  try {
    action();
  } catch (_) {
    return;
  }
  throw StateError('Invalid data accepted');
}

BudgetPlan plan({
  int amount = 100000,
  int days = 10,
  BudgetRollover rollover = BudgetRollover.spread,
  DateTime? start,
}) {
  final d = budgetDay(start ?? DateTime(2026, 12, 1));
  return BudgetPlan(
    id: 'p',
    amount: amount,
    start: d,
    end: d + days - 1,
    rollover: rollover,
  );
}

BudgetProgress at(BudgetPlan p, List<BudgetExpense> e, int day) =>
    BudgetProgress.calculate(p, e, budgetDate(p.start + day));
BudgetExpense expense(
  BudgetPlan p,
  int amount,
  int day, [
  String kind = 'expense',
]) => BudgetExpense(kind, amount, p.start + day);

void main() {
  var checks = 0;
  for (final mode in BudgetRollover.values) {
    final p = plan(rollover: mode);
    check(at(p, [], 0).allowance == 10000, 'Initial allowance');
    check(
      at(p, [expense(p, 5000, 0)], 1).allowance ==
          (mode == BudgetRollover.spread ? 10555 : 15000),
      'Rollover $mode',
    );
    check(
      at(p, [expense(p, 15000, 0)], 1).allowance == 9444,
      'Overspend reduces future $mode',
    );
    check(
      at(p, [expense(p, 15000, 0)], 0).preview(500) == -5500,
      'Negative preview',
    );
    final inputs = [
      expense(p, 700, -1),
      expense(p, 900, 10),
      expense(p, 400, 0),
      expense(p, 100, 0, 'income'),
      expense(p, 200, 0, 'transfer'),
      expense(p, 800, 1),
    ];
    check(at(p, inputs, 0).spent == 400, 'Kinds/range/future exclusion');
    check(at(p, inputs, 1).spent == 1200, 'Next day inclusion');
    check(
      at(p, inputs, 10).completed &&
          at(p, inputs, 10).spent == 1200 &&
          at(p, inputs, 10).daysLeft == 0,
      'Period completion',
    );
    check(
      at(p, inputs, -1).upcoming && at(p, inputs, -1).spent == 0,
      'Future plan',
    );
    check(at(p, [], 1).spent == 0, 'Deletion/undo derives from active records');
    check(
      at(p, [expense(p, 100, 0)], 0).spent == 100,
      'Edit/backdate reflected',
    );
    for (var days = 1; days <= 45; days++) {
      for (final cents in [1, 2, 7, 101, 9999, 100003, Money.maxMinor]) {
        final p = plan(amount: cents, days: days, rollover: mode);
        final e = <BudgetExpense>[];
        var used = 0;
        for (var d = 0; d < days; d++) {
          final status = at(p, e, d);
          final allocation = status.allowance;
          check(allocation >= 0, 'Negative no-overspend allocation');
          used += allocation;
          if (allocation > 0) e.add(expense(p, allocation, d));
          checks++;
        }
        check(
          used == cents && at(p, e, days).remaining == 0,
          'Exact cent conservation',
        );
      }
    }
  }
  final leap = plan(start: DateTime(2028, 2, 28), days: 3);
  check(budgetDate(leap.end) == DateTime(2028, 3, 1), 'Leap boundary');
  check(
    budgetDay(DateTime(2026, 4, 1)) - budgetDay(DateTime(2026, 3, 28)) == 4,
    'Civil DST boundary',
  );
  check(
    plan(start: DateTime(2026, 12, 31), days: 2).days == 2,
    'Year boundary',
  );
  final p = plan();
  final book = BudgetBook([p]);
  final roundTrip = BudgetBook.fromJson(
    jsonDecode(jsonEncode(book.toJson())) as Map<String, dynamic>,
  );
  check(
    roundTrip.current!.amount == p.amount && roundTrip.current!.end == p.end,
    'Persistence round trip',
  );
  rejects(() => plan(amount: 0));
  rejects(() => plan(amount: Money.maxMinor + 1));
  rejects(() => plan(days: 0));
  rejects(() => plan(days: 3661));
  rejects(() => BudgetBook([p, p]));
  rejects(() => BudgetBook.fromJson({'version': 2, 'plans': []}));
  rejects(() => BudgetPlan.fromJson({...p.toJson(), 'amount': 1.2}));
  check(BudgetBook([p.archive()]).current == null, 'Archived budget inactive');
  final legacy = <String, dynamic>{
    'version': 1,
    'plans': [plan(rollover: BudgetRollover.carry).toJson()],
  };
  check(
    BudgetBook.fromJson(legacy).current!.rollover == BudgetRollover.spread,
    'Legacy active plan defaults to distribute',
  );
  final carryBook = BudgetBook([p], rollover: BudgetRollover.carry);
  check(
    BudgetBook.fromJson(
          jsonDecode(jsonEncode(carryBook.toJson())) as Map<String, dynamic>,
        ).current!.rollover ==
        BudgetRollover.carry,
    'Settings carry persists',
  );
  check(
    BudgetBook([
          carryBook.current!.archive(),
          BudgetPlan(
            id: 'new',
            amount: 100,
            start: p.start,
            end: p.end,
            rollover: BudgetRollover.spread,
          ),
        ]).plans.first.rollover ==
        BudgetRollover.carry,
    'Archived policy retained',
  );
  final preview = BudgetFillValues.forAmounts(
    allowance: 10000,
    remaining: 8000,
    draft: 2000,
  );
  final committed = BudgetFillValues.forAmounts(
    allowance: 10000,
    remaining: 6000,
    draft: 0,
  );
  check(
    preview.saved == .8 && preview.preview == .6 && preview.hasDraft,
    'Two fill positions',
  );
  check(
    committed.preview == preview.preview && !committed.hasDraft,
    'Commit never refills preview',
  );
  for (final allowance in [-1, 0, 1, 10000, Money.maxMinor]) {
    for (final left in [-100, 0, 1, 9000, Money.maxMinor]) {
      for (final draft in [0, 100, Money.maxMinor]) {
        final f = BudgetFillValues.forAmounts(
          allowance: allowance,
          remaining: left,
          draft: draft,
        );
        check(
          f.saved.isFinite &&
              f.preview.isFinite &&
              f.saved >= 0 &&
              f.saved <= 1 &&
              f.preview >= 0 &&
              f.preview <= f.saved,
          'Bounded fill ratio',
        );
      }
    }
  }
  final previewPlan = plan();
  final fresh = at(previewPlan, [], 0);
  check(
    fresh.pillPreview(5000).mode == BudgetPillMode.today &&
        fresh.pillPreview(5000).amount == 5000,
    'Keep today while positive',
  );
  check(
    fresh.pillPreview(10000).mode == BudgetPillMode.newDaily &&
        fresh.pillPreview(10000).amount == 10000,
    'Exact exhaustion switches to future days',
  );
  final overdraft = fresh.pillPreview(12000);
  check(
    overdraft.mode == BudgetPillMode.newDaily && overdraft.amount == 9777,
    'Overspend previews future daily amount',
  );
  final savedOverdraft = at(previewPlan, [
    expense(previewPlan, 12000, 0),
  ], 0).pillPreview(0);
  check(
    savedOverdraft.mode == overdraft.mode &&
        savedOverdraft.amount == overdraft.amount,
    'Draft/save New daily continuity',
  );
  check(
    fresh.pillPreview(100001).mode == BudgetPillMode.used &&
        fresh.pillPreview(100001).amount == 0,
    'Period depleted never shows negative pill',
  );
  final finalDay = at(plan(days: 1), [], 0);
  check(
    finalDay.pillPreview(100000).mode == BudgetPillMode.used &&
        finalDay.pillPreview(100000).amount == 0,
    'Last day has no future divisor',
  );
  for (final mode in BudgetRollover.values) {
    final p = plan(rollover: mode);
    for (var d = 0; d < p.days; d++) {
      final status = at(p, [expense(p, 9000, 0)], d);
      for (final draft in [0, 10000, 100000, 200000]) {
        check(
          status.pillPreview(draft).amount >= 0,
          'Pill remains nonnegative for $mode',
        );
      }
    }
  }
  stdout.writeln(
    'Budget checks passed: $checks daily allocations, exact cents, rollover/default persistence, fill boundaries/commit continuity, dates, record changes and strict JSON.',
  );
}
