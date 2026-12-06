import 'dart:io';

import 'package:drift/drift.dart';
import 'package:drift/native.dart';
import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';

part 'database.g.dart';

@DriftDatabase(include: {'schema.drift'})
class AppDatabase extends _$AppDatabase {
  AppDatabase()
    : super(
        LazyDatabase(() async {
          final directory = await getApplicationSupportDirectory();
          await directory.create(recursive: true);
          return NativeDatabase.createInBackground(
            File(p.join(directory.path, 'money.sqlite')),
          );
        }),
      );

  AppDatabase.forTesting(super.executor);

  @override
  int get schemaVersion => 3;

  @override
  MigrationStrategy get migration => MigrationStrategy(
    onCreate: (m) => m.createAll(),
    onUpgrade: (m, from, to) async {
      await customStatement('PRAGMA foreign_keys = OFF');
      await transaction(() async {
        if (from < 2) await m.createTable(quickExpensePresets);
        if (from < 3) {
          await m.addColumn(wallets, wallets.archived);
          await m.addColumn(categories, categories.archived);
          await m.alterTable(TableMigration(entryItems));
          await m.alterTable(TableMigration(quickExpensePresets));
          await m.alterTable(TableMigration(localChanges));
          await m.createTable(appSettings);
        }
        final errors = await customSelect('PRAGMA foreign_key_check').get();
        if (errors.isNotEmpty) {
          throw StateError('Database upgrade has invalid references.');
        }
      });
    },
    beforeOpen: (details) async {
      await customStatement('PRAGMA foreign_keys = ON');
      await transaction(() async {
        for (final wallet in [
          ('cash', 'Cash'),
          ('gcash', 'GCash'),
          ('maya', 'Maya'),
        ]) {
          await into(wallets).insert(
            WalletsCompanion.insert(id: wallet.$1, name: wallet.$2),
            mode: InsertMode.insertOrIgnore,
          );
        }
        for (final category in [
          ('food', 'Food & drinks', 'expense'),
          ('transport', 'Transport', 'expense'),
          ('shopping', 'Shopping', 'expense'),
          ('bills', 'Bills', 'expense'),
          ('other-expense', 'Other', 'expense'),
          ('allowance', 'Allowance', 'income'),
          ('salary', 'Salary', 'income'),
          ('other-income', 'Other income', 'income'),
        ]) {
          await into(categories).insert(
            CategoriesCompanion.insert(
              id: category.$1,
              name: category.$2,
              kind: category.$3,
            ),
            mode: InsertMode.insertOrIgnore,
          );
        }
        // Seed only on creation/upgrade so removed presets stay removed.
        if (details.wasCreated || (details.versionBefore ?? 0) < 2) {
          await into(quickExpensePresets).insert(
            QuickExpensePresetsCompanion.insert(
              id: 'parking',
              name: 'Parking',
              amount: 500,
              walletId: 'cash',
              categoryId: const Value('transport'),
            ),
            mode: InsertMode.insertOrIgnore,
          );
        }
      });
    },
  );
}
