import 'dart:convert';

import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:money_tracker/features/ledger/data/database.dart';
import 'package:money_tracker/features/ledger/data/budget_repository.dart';
import 'package:money_tracker/features/ledger/domain/budget.dart';

BudgetPlan plan(String id) => BudgetPlan(
  id: id,
  amount: 100003,
  start: budgetDay(DateTime(2026, 12, 1)),
  end: budgetDay(DateTime(2026, 12, 10)),
  rollover: BudgetRollover.spread,
);

void main() {
  test('budget restart, replacement, archive leave money and other settings intact', () async {
    final db = AppDatabase.forTesting(NativeDatabase.memory());
    addTearDown(db.close);
    final store = BudgetRepository(db);
    await db
        .into(db.appSettings)
        .insert(AppSettingsCompanion.insert(key: 'currency', value: 'USD'));
    final wallets = await db.select(db.wallets).get();
    await store.save(plan('one'), create: true);
    expect((await BudgetRepository(db).read()).current!.amount, 100003);
    expect(await db.select(db.entries).get(), isEmpty);
    expect(await db.select(db.localChanges).get(), isEmpty);
    expect(await db.select(db.wallets).get(), wallets);
    await store.save(plan('two'), create: true);
    final next = await store.read();
    expect(next.current!.id, 'two');
    expect(next.plans.first.archived, isTrue);
    await store.archive('two');
    expect((await store.read()).current, isNull);
    expect(
      (await db.select(db.appSettings).get())
          .firstWhere((r) => r.key == 'currency')
          .value,
      'USD',
    );
  });
  test('rollover setting applies atomically to current/future plans and preserves history', () async {
    final db = AppDatabase.forTesting(NativeDatabase.memory());
    addTearDown(db.close);
    final store = BudgetRepository(db);
    await store.save(plan('first'), create: true);
    expect((await store.read()).rollover, BudgetRollover.spread);
    await store.setRollover(BudgetRollover.carry);
    expect((await store.read()).current!.rollover, BudgetRollover.carry);
    await store.save(plan('second'), create: true);
    await store.setRollover(BudgetRollover.spread);
    final book = await BudgetRepository(db).read();
    expect(book.current!.rollover, BudgetRollover.spread);
    expect(book.plans.first.rollover, BudgetRollover.carry);
    expect(book.plans.first.archived, isTrue);
    expect(await db.select(db.entries).get(), isEmpty);
  });
  test('corrupt metadata is surfaced and never overwritten by save', () async {
    final db = AppDatabase.forTesting(NativeDatabase.memory());
    addTearDown(db.close);
    await db
        .into(db.appSettings)
        .insert(
          AppSettingsCompanion.insert(
            key: BudgetRepository.storageKey,
            value: '{bad',
          ),
        );
    final store = BudgetRepository(db);
    await expectLater(store.read(), throwsA(isA<FormatException>()));
    await expectLater(
      store.save(plan('one'), create: true),
      throwsA(isA<FormatException>()),
    );
    expect((await db.select(db.appSettings).get()).single.value, '{bad');
  });
  test(
    'stale edit and duplicate create roll back without replacing the plan',
    () async {
      final db = AppDatabase.forTesting(NativeDatabase.memory());
      addTearDown(db.close);
      final store = BudgetRepository(db);
      await store.save(plan('one'), create: true);
      final before = jsonEncode((await store.read()).toJson());
      await expectLater(
        store.save(plan('one'), create: true),
        throwsStateError,
      );
      await expectLater(
        store.save(plan('other'), create: false),
        throwsStateError,
      );
      expect(jsonEncode((await store.read()).toJson()), before);
    },
  );
}
