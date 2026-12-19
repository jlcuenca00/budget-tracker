import 'dart:io';

import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:money_tracker/core/amount_input.dart';
import 'package:money_tracker/features/ledger/data/database.dart';
import 'package:money_tracker/features/ledger/data/ledger_repository.dart';
import 'package:money_tracker/features/ledger/data/lists_repository.dart';
import 'package:money_tracker/features/ledger/data/preferences_repository.dart';
import 'package:money_tracker/features/ledger/domain/ledger.dart';

void main() {
  late AppDatabase db;
  late LedgerRepository ledger;
  late ListsRepository lists;
  setUp(() async {
    db = AppDatabase.forTesting(NativeDatabase.memory());
    ledger = LedgerRepository(db);
    lists = ListsRepository(db);
    await db
        .into(db.wallets)
        .insert(WalletsCompanion.insert(id: 'maya', name: 'Maya'));
  });
  tearDown(() => db.close());
  EntryDraft expense(
    int amount, {
    String wallet = 'cash',
    String? category,
    EntryKind kind = EntryKind.expense,
  }) => EntryDraft(
    kind: kind,
    walletId: wallet,
    amount: amount,
    title: kind.name,
    occurredAt: DateTime(2026, 12, 6),
    items: [SplitItem(name: 'Item', amount: amount, categoryId: category)],
  );

  test(
    'repeated list archival is idempotent and unknown IDs are reported',
    () async {
      await lists.setWalletArchived('gcash', true);
      await lists.setWalletArchived('maya', true);
      await lists.setWalletArchived('maya', true);
      expect((await ledger.watch().first).activeWallets.single.id, 'cash');
      await expectLater(
        lists.setWalletArchived('cash', true),
        throwsArgumentError,
      );
      await expectLater(
        lists.setWalletArchived('missing', true),
        throwsStateError,
      );
      await expectLater(
        lists.setCategoryArchived('missing', true),
        throwsStateError,
      );
    },
  );

  test(
    'live snapshots exclude tombstone items, while redo retains them on disk',
    () async {
      final id = await ledger.create(expense(500, category: 'food'));
      await ledger.delete(id);
      expect((await ledger.watch().first).items, isEmpty);
      expect(await db.select(db.entryItems).get(), hasLength(1));
      await ledger.restore(id);
      expect((await ledger.watch().first).items.single.categoryId, 'food');
    },
  );

  test('a failed redo rolls back restoration and its change marker', () async {
    final id = await ledger.create(expense(500));
    await ledger.delete(id);
    await db.customStatement(
      "CREATE TRIGGER reject_redo BEFORE INSERT ON local_changes WHEN NEW.operation = 'update' BEGIN SELECT RAISE(ABORT, 'forced outbox failure'); END",
    );
    await expectLater(ledger.restore(id), throwsA(anything));
    expect((await ledger.watch().first).entries, isEmpty);
    expect((await db.select(db.entries).get()).single.deletedAt, isNotNull);
    expect(await db.select(db.localChanges).get(), hasLength(2));
    await expectLater(ledger.restore('missing'), throwsStateError);
  });

  test(
    'rejected precision and zero explain why without changing the amount',
    () {
      final input = AmountInput();
      input.press('0');
      expect(input.message, contains('greater than zero'));
      for (final key in ['5', '.', '2', '5']) {
        input.press(key);
      }
      input.press('9');
      expect(input.text, '5.25');
      expect(input.message, contains('two decimal places'));
      input.press('backspace');
      expect(input.message, isNull);
      expect(input.text, '5.2');
    },
  );

  test('redo restores the same entry and splits exactly once', () async {
    final id = await ledger.create(expense(500));
    final before = await ledger.watch().first;
    await ledger.delete(id);
    expect((await ledger.watch().first).entries, isEmpty);
    await ledger.restore(id);
    await ledger.restore(id);
    final after = await ledger.watch().first;
    expect(after.entries.single.id, id);
    expect(after.entries.single.createdAt, before.entries.single.createdAt);
    expect(after.balance('cash'), -500);
    expect(after.items.length, before.items.length);
  });

  test(
    'decimal keypad rejects operators, extra decimal places and zero saves',
    () {
      final input = AmountInput();
      expect(input.minor, isNull);
      for (final key in ['0', '5', '.', '2', '5', '9', '+']) {
        input.press(key);
      }
      expect(input.text, '5.25');
      expect(input.minor, 525);
      input.press('backspace');
      expect(input.minor, 520);
      input.press('C');
      input.press('.');
      input.press('5');
      expect(input.minor, 50);
      input.clear();
      input.press('1');
      input.press('.');
      expect(input.minor, 100);
      for (var i = 0; i < 30; i++) {
        input.press('9');
      }
      expect(input.text, '1.99');
      input.clear();
      for (var i = 0; i < 20; i++) {
        input.press('9');
      }
      expect(input.minor, isNull);
    },
  );
  test('uncategorized money is NULL and atomic editing preserves identity and fixes totals', () async {
    final id = await ledger.create(expense(500));
    var state = await ledger.watch().first;
    expect(state.items.single.categoryId, isNull);
    final created = state.entries.single.createdAt;
    await ledger.update(id, expense(750, wallet: 'gcash', category: 'food'));
    state = await ledger.watch().first;
    expect(state.entries.single.id, id);
    expect(state.entries.single.createdAt, created);
    expect(state.balance('cash'), 0);
    expect(state.balance('gcash'), -750);
    expect(state.items.single.categoryId, 'food');
    await ledger.update(
      id,
      expense(1000, wallet: 'gcash', kind: EntryKind.income),
    );
    state = await ledger.watch().first;
    expect(state.balance('gcash'), 1000);
    expect(state.items.single.categoryId, isNull);
    expect(
      (await db.select(db.localChanges).get()).map((e) => e.operation).toList(),
      ['create', 'update', 'update'],
    );
    await ledger.delete(id);
    await expectLater(ledger.update(id, expense(500)), throwsStateError);
  });
  test(
    'failed edits roll back amount, wallet, split items and change marker',
    () async {
      final id = await ledger.create(expense(500, category: 'food'));
      await db.customStatement(
        "CREATE TRIGGER fail_edit BEFORE INSERT ON entry_items BEGIN SELECT RAISE(ABORT, 'forced failure'); END;",
      );
      await expectLater(
        ledger.update(id, expense(1000, wallet: 'gcash')),
        throwsA(anything),
      );
      final state = await ledger.watch().first;
      expect(state.balance('cash'), -500);
      expect(state.balance('gcash'), 0);
      expect(state.items.single.categoryId, 'food');
      expect(await db.select(db.localChanges).get(), hasLength(1));
    },
  );
  test(
    'wallets/categories can be customized and removal preserves records',
    () async {
      await lists.saveWallet('My bank');
      var state = await ledger.watch().first;
      final bank = state.activeWallets.firstWhere((w) => w.name == 'My bank');
      await lists.saveWallet('BPI', id: bank.id);
      await lists.saveCategory('Parking tips', 'expense');
      state = await ledger.watch().first;
      final category = state.activeCategories.firstWhere(
        (c) => c.name == 'Parking tips',
      );
      await ledger.create(expense(100, wallet: bank.id, category: category.id));
      await expectLater(
        lists.setWalletArchived(bank.id, true),
        throwsArgumentError,
      );
      await lists.setCategoryArchived(category.id, true);
      state = await ledger.watch().first;
      expect(
        state.categories.firstWhere((c) => c.id == category.id).archived,
        1,
      );
      expect(state.items.single.categoryId, category.id);
      await expectLater(
        ledger.create(expense(100, category: category.id)),
        throwsArgumentError,
      );
      await lists.setWalletArchived('maya', true);
      state = await ledger.watch().first;
      expect(state.activeWallets.any((w) => w.id == 'maya'), isFalse);
      expect(state.wallets.any((w) => w.id == 'maya'), isTrue);
      await expectLater(
        ledger.create(expense(100, wallet: 'maya')),
        throwsArgumentError,
      );
      await lists.setWalletArchived('maya', false);
      expect(
        (await ledger.watch().first).activeWallets.any((w) => w.id == 'maya'),
        isTrue,
      );
    },
  );
  test(
    'edits and undo restore a removed wallet when they return money to it',
    () async {
      await db.select(db.wallets).get();
      final income = await ledger.create(
        expense(500, wallet: 'maya', kind: EntryKind.income),
      );
      final spent = await ledger.create(expense(500, wallet: 'maya'));
      await lists.setWalletArchived('maya', true);
      await ledger.delete(spent);
      final state = await ledger.watch().first;
      expect(state.balance('maya'), 500);
      expect(state.activeWallets.any((w) => w.id == 'maya'), isTrue);
      expect(state.entries.single.id, income);
    },
  );
  test(
    'theme, sound, haptics, remembered wallet and removed lists persist',
    () async {
      final dir = await Directory.systemTemp.createTemp('arcade-settings-');
      var disk = AppDatabase.forTesting(
        NativeDatabase(File('${dir.path}/db.sqlite')),
      );
      try {
        await disk
            .into(disk.wallets)
            .insert(WalletsCompanion.insert(id: 'maya', name: 'Maya'));
        var settings = PreferencesRepository(disk);
        final defaults = await settings.watch().first;
        expect(defaults.theme, PreferredTheme.system);
        expect(defaults.sound, isTrue);
        expect(defaults.haptics, isTrue);
        expect(defaults.navigationHintDismissed, isFalse);
        await settings.setTheme(PreferredTheme.dark);
        await settings.setSound(false);
        await settings.setHaptics(false);
        await settings.setWallet('gcash');
        await settings.dismissNavigationHint();
        await ListsRepository(disk).setWalletArchived('maya', true);
        await disk.close();
        disk = AppDatabase.forTesting(
          NativeDatabase(File('${dir.path}/db.sqlite')),
        );
        settings = PreferencesRepository(disk);
        final saved = await settings.watch().first;
        expect(saved.theme, PreferredTheme.dark);
        expect(saved.sound, isFalse);
        expect(saved.haptics, isFalse);
        expect(saved.walletId, 'gcash');
        expect(saved.navigationHintDismissed, isTrue);
        expect(
          (await LedgerRepository(
            disk,
          ).watch().first).activeWallets.any((w) => w.id == 'maya'),
          isFalse,
        );
      } finally {
        await disk.close();
        await dir.delete(recursive: true);
      }
    },
  );
  test('v2 upgrade preserves custom wallets, presets, splits and pending change sequence', () async {
    final sql = File('docs/schemas/v2.sql').readAsStringSync();
    final upgraded = AppDatabase.forTesting(
      NativeDatabase.memory(
        setup: (raw) {
          raw.execute(sql);
          raw.execute(
            "INSERT INTO wallets(id,name) VALUES ('cash','Pocket'),('gcash','My bank')",
          );
          raw.execute(
            "INSERT INTO categories(id,name,kind) VALUES ('custom','Tips','expense')",
          );
          raw.execute(
            "INSERT INTO entries(id,kind,wallet_id,amount,title,occurred_at,created_at) VALUES ('old','expense','gcash',500,'Before',1,1)",
          );
          raw.execute(
            "INSERT INTO entry_items(id,entry_id,name,amount,category_id) VALUES ('olditem','old','Tip',500,'custom')",
          );
          raw.execute(
            "INSERT INTO quick_expense_presets(id,name,amount,wallet_id,category_id) VALUES ('custom-preset','Tip',500,'cash','custom')",
          );
          raw.execute(
            "INSERT INTO local_changes(sequence,mutation_id,entity_id,operation,created_at) VALUES (47,'pending','old','create',1)",
          );
          raw.execute('PRAGMA user_version = 2');
        },
      ),
    );
    try {
      final repository = LedgerRepository(upgraded);
      var state = await repository.watch().first;
      expect(state.wallets.firstWhere((w) => w.id == 'cash').name, 'Pocket');
      expect(state.balance('gcash'), -500);
      expect(state.items.single.categoryId, 'custom');
      expect(
        (await upgraded.select(upgraded.quickExpensePresets).get()).single.id,
        'custom-preset',
      );
      expect(
        (await upgraded.select(upgraded.localChanges).get()).single.sequence,
        47,
      );
      await repository.update('old', expense(700, wallet: 'gcash'));
      state = await repository.watch().first;
      expect(state.items.single.categoryId, isNull);
      expect(
        (await upgraded.select(upgraded.localChanges).get()).last.sequence,
        greaterThan(47),
      );
      expect(
        await upgraded.customSelect('PRAGMA foreign_key_check').get(),
        isEmpty,
      );
    } finally {
      await upgraded.close();
    }
  });
}
