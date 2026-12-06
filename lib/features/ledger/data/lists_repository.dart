import 'package:drift/drift.dart';
import 'package:uuid/uuid.dart';

import 'database.dart';
import 'ledger_repository.dart';

class ListsRepository {
  ListsRepository(this.db);
  final AppDatabase db;
  String _name(String name) {
    final value = name.trim();
    if (value.isEmpty || value.length > 60) {
      throw ArgumentError('Use a name of 1–60 characters.');
    }
    return value;
  }

  Future<void> saveWallet(String name, {String? id}) async {
    final value = _name(name);
    if (id == null) {
      await db
          .into(db.wallets)
          .insert(WalletsCompanion.insert(id: const Uuid().v4(), name: value));
    } else {
      final count = await (db.update(db.wallets)..where((w) => w.id.equals(id)))
          .write(WalletsCompanion(name: Value(value)));
      if (count != 1) throw StateError('Wallet no longer exists.');
    }
  }

  Future<void> setWalletArchived(String id, bool archived) =>
      db.transaction(() async {
        final current = await (db.select(
          db.wallets,
        )..where((w) => w.id.equals(id))).getSingleOrNull();
        if (current == null) {
          throw StateError('Wallet no longer exists.');
        }
        if ((current.archived == 1) == archived) return;
        if (archived) {
          final active = await (db.select(
            db.wallets,
          )..where((w) => w.archived.equals(0))).get();
          if (active.length <= 1) {
            throw ArgumentError('Keep at least one active wallet.');
          }
          final entries = await (db.select(
            db.entries,
          )..where((e) => e.deletedAt.isNull())).get();
          if (LedgerSnapshot([], [], entries, []).balance(id) != 0) {
            throw ArgumentError(
              'Move this balance first: Activity → Add transaction → Transfer. Then hide the wallet.',
            );
          }
          final shortcuts = await (db.select(
            db.quickExpensePresets,
          )..where((p) => p.walletId.equals(id))).get();
          if (shortcuts.isNotEmpty) {
            throw ArgumentError(
              'This wallet has shortcuts. Open More → Expense shortcuts to change or remove them, then hide it.',
            );
          }
        }
        await (db.update(db.wallets)..where((w) => w.id.equals(id))).write(
          WalletsCompanion(archived: Value(archived ? 1 : 0)),
        );
      });
  Future<void> saveCategory(String name, String kind, {String? id}) async {
    final value = _name(name);
    if (!['expense', 'income'].contains(kind)) {
      throw ArgumentError('Choose expense or income.');
    }
    if (id == null) {
      await db
          .into(db.categories)
          .insert(
            CategoriesCompanion.insert(
              id: const Uuid().v4(),
              name: value,
              kind: kind,
            ),
          );
    } else {
      final count =
          await (db.update(db.categories)
                ..where((c) => c.id.equals(id) & c.kind.equals(kind)))
              .write(CategoriesCompanion(name: Value(value)));
      if (count != 1) {
        throw StateError('Category no longer exists or has another type.');
      }
    }
  }

  Future<void> setCategoryArchived(String id, bool archived) =>
      db.transaction(() async {
        final current = await (db.select(
          db.categories,
        )..where((c) => c.id.equals(id))).getSingleOrNull();
        if (current == null) {
          throw StateError('Category no longer exists.');
        }
        if ((current.archived == 1) == archived) return;
        if (archived) {
          final shortcuts = await (db.select(
            db.quickExpensePresets,
          )..where((p) => p.categoryId.equals(id))).get();
          if (shortcuts.isNotEmpty) {
            throw ArgumentError(
              'This category has shortcuts. Open More → Expense shortcuts to change or remove them, then hide it.',
            );
          }
        }
        await (db.update(db.categories)..where((c) => c.id.equals(id))).write(
          CategoriesCompanion(archived: Value(archived ? 1 : 0)),
        );
      });
}
