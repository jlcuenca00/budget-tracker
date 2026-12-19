import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:money_tracker/app/providers.dart';
import 'package:money_tracker/features/ledger/data/database.dart';
import 'package:money_tracker/features/ledger/data/ledger_repository.dart';
import 'package:money_tracker/features/ledger/domain/ledger.dart';
import 'package:money_tracker/features/ledger/domain/budget.dart';
import 'package:money_tracker/features/onboarding/practice_session.dart';

void main() {
  test(
    'practice commits, edits, Undo and budgets never modify personal tables',
    () async {
      final personal = AppDatabase.forTesting(NativeDatabase.memory());
      addTearDown(personal.close);
      final real = LedgerRepository(personal);
      EntryDraft draft(EntryKind kind, int amount) => EntryDraft(
        kind: kind,
        walletId: 'cash',
        amount: amount,
        title: 'Practice',
        occurredAt: DateTime.now(),
        items: [SplitItem(name: 'Practice', amount: amount)],
      );
      await real.create(draft(EntryKind.income, 10000));
      Future<Map<String, Object>> dump() async => {
        for (final table in personal.allTables)
          table.actualTableName:
              (await personal
                      .customSelect('SELECT * FROM "${table.actualTableName}"')
                      .get())
                  .map((row) => row.data)
                  .toList(),
      };
      final before = await dump();
      final session = PracticeSession();
      addTearDown(session.close);
      expect(session.container.read(databaseProvider), same(session.db));
      expect(session.db, isNot(same(personal)));
      final ledger = session.container.read(ledgerRepositoryProvider);
      final budgets = session.container.read(budgetRepositoryProvider);
      session.guide.start();
      final expense = await ledger.create(draft(EntryKind.expense, 500));
      expect(session.guide.step, 1);
      await ledger.create(draft(EntryKind.income, 2000));
      expect(session.guide.step, 2);
      await ledger.update(expense, draft(EntryKind.expense, 700));
      expect(session.guide.step, 3);
      await ledger.delete(expense);
      await ledger.restore(expense);
      await ledger.delete(expense);
      expect(session.guide.step, 6);
      final day = budgetDay(DateTime.now());
      await budgets.save(
        BudgetPlan(
          id: 'practice',
          amount: 10000,
          start: day,
          end: day + 2,
          rollover: BudgetRollover.spread,
        ),
        create: true,
      );
      expect(session.guide.step, 7);
      await ledger.create(draft(EntryKind.expense, 500));
      expect(session.guide.step, 8);
      await ledger.create(draft(EntryKind.expense, 10000));
      expect(session.guide.step, 9);
      await budgets.archive('practice');
      expect(session.guide.finished, isTrue);
      expect(await dump(), equals(before));
      await session.close();
      await session.close(); // Skip/completion cleanup must be idempotent.
      expect(await dump(), equals(before));
      final replay = PracticeSession();
      addTearDown(replay.close);
      expect(
        (await replay.container.read(ledgerRepositoryProvider).watch().first)
            .entries,
        isEmpty,
      );
      expect(
        (await replay.container.read(budgetRepositoryProvider).read()).plans,
        isEmpty,
      );
    },
  );

  test('failed practice save does not advance the lesson', () async {
    final session = PracticeSession();
    addTearDown(session.close);
    session.guide.start();
    final ledger = session.container.read(ledgerRepositoryProvider);
    await expectLater(
      ledger.create(
        EntryDraft(
          kind: EntryKind.expense,
          walletId: 'missing',
          amount: 500,
          title: '',
          occurredAt: DateTime.now(),
          items: const [SplitItem(name: 'Practice', amount: 500)],
        ),
      ),
      throwsA(anything),
    );
    expect(session.guide.step, 0);
  });
}
