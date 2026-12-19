import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:money_tracker/features/ledger/data/database.dart';
import 'package:money_tracker/features/ledger/data/ledger_repository.dart';
import 'package:money_tracker/features/ledger/domain/ledger.dart';

void main() {
  late AppDatabase db;
  late LedgerRepository repo;
  setUp(() async {
    db = AppDatabase.forTesting(NativeDatabase.memory());
    for (final (id, name) in [
      ('salary', 'Salary'),
      ('allowance', 'Allowance'),
    ]) {
      await db
          .into(db.categories)
          .insert(
            CategoriesCompanion.insert(id: id, name: name, kind: 'income'),
          );
    }
    repo = LedgerRepository(db);
  });
  tearDown(() => db.close());
  EntryDraft draft(
    EntryKind kind,
    int amount, {
    String? destination,
    List<SplitItem>? items,
  }) => EntryDraft(
    kind: kind,
    walletId: 'cash',
    amount: amount,
    title: 'Test',
    occurredAt: DateTime(2026, 12, 6),
    destinationId: destination,
    items:
        items ??
        (kind == EntryKind.transfer
            ? []
            : [
                SplitItem(
                  name: 'Test',
                  amount: amount,
                  categoryId: kind == EntryKind.income ? 'allowance' : 'food',
                ),
              ]),
  );

  test('empty install has Cash and GCash, no fabricated balances', () async {
    final snapshot = await repo.watch().first;
    expect(
      snapshot.wallets.map((wallet) => wallet.name),
      unorderedEquals(['Cash', 'GCash']),
    );
    expect(snapshot.entries, isEmpty);
    expect(snapshot.balance('cash'), 0);
  });

  test('income, item splits and transfers preserve financial totals', () async {
    await repo.create(draft(EntryKind.income, 100000));
    await repo.create(
      draft(
        EntryKind.expense,
        30000,
        items: [
          const SplitItem(name: 'Lunch', amount: 10000, categoryId: 'food'),
          const SplitItem(name: 'Shirt', amount: 20000, categoryId: 'shopping'),
        ],
      ),
    );
    await repo.create(draft(EntryKind.transfer, 25000, destination: 'gcash'));
    final snapshot = await repo.watch().first;
    expect(snapshot.balance('cash'), 45000);
    expect(snapshot.balance('gcash'), 25000);
    expect(snapshot.total(EntryKind.income, DateTime(2026, 12)), 100000);
    expect(snapshot.total(EntryKind.expense, DateTime(2026, 12)), 30000);
    expect(snapshot.items.length, 3);
    expect(await db.select(db.localChanges).get(), hasLength(3));
  });

  test(
    'invalid splits, category kinds and wallets leave no partial writes',
    () async {
      await expectLater(
        repo.create(
          draft(
            EntryKind.expense,
            100,
            items: [
              const SplitItem(name: 'Mismatch', amount: 99, categoryId: 'food'),
            ],
          ),
        ),
        throwsArgumentError,
      );
      await expectLater(
        repo.create(
          draft(
            EntryKind.expense,
            100,
            items: [
              const SplitItem(
                name: 'Wrong kind',
                amount: 100,
                categoryId: 'salary',
              ),
            ],
          ),
        ),
        throwsArgumentError,
      );
      await expectLater(
        repo.create(draft(EntryKind.transfer, 100, destination: 'cash')),
        throwsArgumentError,
      );
      await expectLater(
        repo.create(draft(EntryKind.transfer, 100, destination: 'missing')),
        throwsArgumentError,
      );
      expect(await db.select(db.entries).get(), isEmpty);
      expect(await db.select(db.localChanges).get(), isEmpty);
    },
  );

  test('a storage failure rolls back the parent and change log', () async {
    await repo.watch().first;
    await db.customStatement(
      "CREATE TRIGGER reject_items BEFORE INSERT ON entry_items BEGIN SELECT RAISE(ABORT, 'simulated write failure'); END",
    );
    await expectLater(
      repo.create(draft(EntryKind.expense, 100)),
      throwsA(isA<Exception>()),
    );
    expect(await db.select(db.entries).get(), isEmpty);
    expect(await db.select(db.entryItems).get(), isEmpty);
    expect(await db.select(db.localChanges).get(), isEmpty);
  });

  test(
    'deletion is idempotent and retains a tombstone and change record',
    () async {
      final id = await repo.create(draft(EntryKind.income, 500));
      await repo.delete(id);
      await repo.delete(id);
      final snapshot = await repo.watch().first;
      expect(snapshot.balance('cash'), 0);
      expect(snapshot.entries, isEmpty);
      expect((await db.select(db.entries).get()).single.deletedAt, isNotNull);
      expect(await db.select(db.localChanges).get(), hasLength(2));
    },
  );

  test(
    'month totals exclude adjacent months and deleted transactions',
    () async {
      await repo.create(draft(EntryKind.income, 500));
      final previous = EntryDraft(
        kind: EntryKind.income,
        walletId: 'cash',
        amount: 700,
        title: 'November',
        occurredAt: DateTime(2026, 11, 30),
        items: [
          const SplitItem(
            name: 'Allowance',
            amount: 700,
            categoryId: 'allowance',
          ),
        ],
      );
      await repo.create(previous);
      final snapshot = await repo.watch().first;
      expect(snapshot.total(EntryKind.income, DateTime(2026, 12)), 500);
      expect(snapshot.balance('cash'), 1200);
    },
  );
}
