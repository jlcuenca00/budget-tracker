import 'dart:io';

import 'package:drift/drift.dart' show Value;
import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:money_tracker/features/ledger/data/database.dart';
import 'package:money_tracker/features/ledger/data/ledger_repository.dart';
import 'package:money_tracker/features/ledger/data/preset_repository.dart';
import 'package:money_tracker/features/ledger/domain/ledger.dart';

void main() {
  late AppDatabase db;
  late LedgerRepository ledger;
  late PresetRepository presets;
  setUp(() async {
    db = AppDatabase.forTesting(NativeDatabase.memory());
    ledger = LedgerRepository(db);
    presets = PresetRepository(db, ledger);
    await db
        .into(db.quickExpensePresets)
        .insert(
          QuickExpensePresetsCompanion.insert(
            id: 'parking',
            name: 'Parking',
            amount: 500,
            walletId: 'cash',
            categoryId: const Value('transport'),
          ),
        );
    await db
        .into(db.categories)
        .insert(
          CategoriesCompanion.insert(
            id: 'salary',
            name: 'Salary',
            kind: 'income',
          ),
        );
  });
  tearDown(() => db.close());

  test('a saved shortcut creates no spending until used; repeat taps and undo are exact', () async {
    expect((await presets.watch().first).single.amount, 500);
    expect((await ledger.watch().first).entries, isEmpty);
    final now = DateTime(2026, 12, 6, 12);
    final first = await presets.use('parking', now: now);
    final second = await presets.use('parking', now: now);
    expect(first, isNot(second));
    var state = await ledger.watch().first;
    expect(state.balance('cash'), -1000);
    expect(state.total(EntryKind.expense, now), 1000);
    expect(state.entries, hasLength(2));
    expect(state.items.every((i) => i.categoryId == 'transport'), isTrue);
    await ledger.delete(second);
    await ledger.delete(second);
    state = await ledger.watch().first;
    expect(state.balance('cash'), -500);
    expect(state.entries.single.id, first);
    expect(await db.select(db.localChanges).get(), hasLength(3));
  });

  test('editing affects future uses only and invalid settings leave no partial changes', () async {
    final first = await presets.use('parking');
    await presets.save(
      id: 'parking',
      name: 'Parking tip',
      amount: 1000,
      walletId: 'gcash',
      categoryId: 'other-expense',
    );
    final saved = await presets.useWithDetails('parking');
    final state = await ledger.watch().first;
    expect(state.entries.firstWhere((e) => e.id == first).title, 'Parking');
    final entry = state.entries.singleWhere((e) => e.id == saved.id);
    expect(saved.preset.name, entry.title);
    expect(saved.preset.amount, entry.amount);
    expect(saved.preset.walletId, entry.walletId);
    expect(state.balance('cash'), -500);
    expect(state.balance('gcash'), -1000);
    for (final category in ['salary', 'missing']) {
      await expectLater(
        presets.save(
          id: 'parking',
          name: 'Bad',
          amount: 500,
          walletId: 'cash',
          categoryId: category,
        ),
        throwsArgumentError,
      );
    }
    await expectLater(
      presets.save(
        name: 'Bad',
        amount: 500,
        walletId: 'missing',
        categoryId: 'food',
      ),
      throwsArgumentError,
    );
    await expectLater(
      presets.save(
        name: 'Bad',
        amount: 0,
        walletId: 'cash',
        categoryId: 'food',
      ),
      throwsArgumentError,
    );
    expect((await presets.watch().first).single.name, 'Parking tip');
    await presets.remove('parking');
    await expectLater(presets.use('parking'), throwsStateError);
    expect((await ledger.watch().first).entries, hasLength(2));
  });

  test(
    'a failed quick save rolls back the entry, items and local change marker',
    () async {
      await presets.watch().first;
      await db.customStatement(
        "CREATE TRIGGER fail_preset_item BEFORE INSERT ON entry_items BEGIN SELECT RAISE(ABORT, 'forced failure'); END;",
      );
      await expectLater(presets.use('parking'), throwsA(anything));
      expect((await ledger.watch().first).entries, isEmpty);
      expect(await db.select(db.entryItems).get(), isEmpty);
      expect(await db.select(db.localChanges).get(), isEmpty);
    },
  );

  test(
    'reopening preserves custom shortcuts without creating a starter shortcut',
    () async {
      final directory = await Directory.systemTemp.createTemp(
        'preset-persistence-',
      );
      var disk = AppDatabase.forTesting(
        NativeDatabase(File('${directory.path}/db.sqlite')),
      );
      try {
        var repository = PresetRepository(disk, LedgerRepository(disk));
        expect(await repository.watch().first, isEmpty);
        final fresh = await LedgerRepository(disk).watch().first;
        expect(
          fresh.wallets.map((w) => w.name),
          unorderedEquals(['Cash', 'GCash']),
        );
        expect(
          fresh.categories.map((c) => c.name),
          unorderedEquals(['Food', 'Transport', 'Shopping', 'Bills', 'Other']),
        );
        await disk.customStatement("DELETE FROM categories WHERE id = 'food'");
        await repository.save(
          name: 'Fuel',
          amount: 10000,
          walletId: 'cash',
          categoryId: 'transport',
        );
        await disk.close();
        disk = AppDatabase.forTesting(
          NativeDatabase(File('${directory.path}/db.sqlite')),
        );
        repository = PresetRepository(disk, LedgerRepository(disk));
        expect((await repository.watch().first).single.name, 'Fuel');
        expect(
          (await LedgerRepository(
            disk,
          ).watch().first).categories.map((c) => c.id),
          isNot(contains('food')),
        );
      } finally {
        await disk.close();
        await directory.delete(recursive: true);
      }
    },
  );

  test(
    'v1 to v2 upgrade preserves ledger rows, splits, tombstones and outbox',
    () async {
      final oldSql = File('docs/schemas/v1.sql').readAsStringSync();
      final migrated = AppDatabase.forTesting(
        NativeDatabase.memory(
          setup: (raw) {
            raw.execute(oldSql);
            raw.execute(
              "INSERT INTO wallets(id,name) VALUES ('cash','Cash'),('gcash','GCash')",
            );
            raw.execute(
              "INSERT INTO categories(id,name,kind) VALUES ('food','Food','expense'),('salary','Salary','income')",
            );
            raw.execute(
              "INSERT INTO entries(id,kind,wallet_id,amount,title,occurred_at,created_at) VALUES ('income','income','cash',100000,'Existing income',1,1)",
            );
            raw.execute(
              "INSERT INTO entries(id,kind,wallet_id,amount,title,occurred_at,created_at) VALUES ('lunch','expense','cash',15000,'Existing lunch',2,2)",
            );
            raw.execute(
              "INSERT INTO entry_items(id,entry_id,name,amount,category_id) VALUES ('i','income','Income',100000,'salary'),('f','lunch','Lunch',15000,'food')",
            );
            raw.execute(
              "INSERT INTO entries(id,kind,wallet_id,destination_id,amount,title,occurred_at,created_at) VALUES ('transfer','transfer','cash','gcash',20000,'Existing transfer',3,3)",
            );
            raw.execute(
              "INSERT INTO entries(id,kind,wallet_id,amount,title,occurred_at,created_at,deleted_at) VALUES ('deleted','expense','cash',100,'Deleted',4,4,5)",
            );
            raw.execute(
              "INSERT INTO local_changes(mutation_id,entity_id,operation,created_at) VALUES ('old-marker','lunch','create',2)",
            );
            raw.execute('PRAGMA user_version = 1');
          },
        ),
      );
      try {
        final state = await LedgerRepository(migrated).watch().first;
        expect(state.balance('cash'), 65000);
        expect(state.balance('gcash'), 20000);
        expect(state.items, hasLength(2));
        expect(state.entries, hasLength(3));
        expect(await migrated.select(migrated.entries).get(), hasLength(4));
        expect(
          (await migrated.select(migrated.localChanges).get())
              .single
              .mutationId,
          'old-marker',
        );
        expect(
          await migrated.select(migrated.quickExpensePresets).get(),
          isEmpty,
        );
        // Compare all table definitions against a fresh v2 database, not just one added column.
        Future<Map<String, Object?>> schemaOf(AppDatabase database) async {
          final tables = await database
              .customSelect(
                "SELECT name FROM sqlite_master WHERE type='table' AND name NOT LIKE 'sqlite_%' ORDER BY name",
              )
              .get();
          final result = <String, Object?>{};
          for (final table in tables) {
            final name = table.read<String>('name');
            result[name] = [
              (await database.customSelect('PRAGMA table_info("$name")').get())
                  .map((r) => r.data)
                  .toList(),
              (await database
                      .customSelect('PRAGMA foreign_key_list("$name")')
                      .get())
                  .map((r) => r.data)
                  .toList(),
              (await database.customSelect('PRAGMA index_list("$name")').get())
                  .map((r) => r.data)
                  .toList(),
            ];
          }
          return result;
        }

        await presets.watch().first;
        expect(await schemaOf(migrated), await schemaOf(db));
      } finally {
        await migrated.close();
      }
    },
  );
}
