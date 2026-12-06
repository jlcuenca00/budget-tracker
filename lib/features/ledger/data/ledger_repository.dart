import 'package:drift/drift.dart';
import 'package:uuid/uuid.dart';

import '../domain/ledger.dart';
import 'database.dart';

class LedgerSnapshot {
  const LedgerSnapshot(this.wallets, this.categories, this.entries, this.items);
  final List<Wallet> wallets;
  final List<Category> categories;
  final List<Entry> entries;
  final List<EntryItem> items;

  int balance(String walletId) => entries.fold(0, (sum, e) {
    if (e.kind == 'transfer') {
      return sum +
          (e.destinationId == walletId ? e.amount : 0) -
          (e.walletId == walletId ? e.amount : 0);
    }
    return sum +
        (e.walletId == walletId
            ? (e.kind == 'income' ? e.amount : -e.amount)
            : 0);
  });

  List<Entry> inMonth(DateTime month) {
    final start = DateTime(month.year, month.month).millisecondsSinceEpoch;
    final end = DateTime(month.year, month.month + 1).millisecondsSinceEpoch;
    return entries
        .where((e) => e.occurredAt >= start && e.occurredAt < end)
        .toList();
  }

  int total(EntryKind kind, DateTime month) =>
      inMonth(month)
          .where((e) => e.kind == kind.name)
          .fold(0, (sum, e) => sum + e.amount);
}

class LedgerRepository {
  LedgerRepository(this.db);
  final AppDatabase db;
  static const _uuid = Uuid();

  Stream<LedgerSnapshot> watch() =>
      (db.select(db.entries)
            ..where((e) => e.deletedAt.isNull())
            ..orderBy([
              (e) => OrderingTerm.desc(e.occurredAt),
              (e) => OrderingTerm.desc(e.createdAt),
            ]))
          .watch()
          .asyncMap(
            (entries) async => LedgerSnapshot(
              await db.select(db.wallets).get(),
              await db.select(db.categories).get(),
              entries,
              await db.select(db.entryItems).get(),
            ),
          );

  Future<String> create(EntryDraft draft) async {
    draft.validate();
    final id = _uuid.v4();
    final now = DateTime.now().toUtc().millisecondsSinceEpoch;
    await db.transaction(() async {
      final wallets = await db.select(db.wallets).get();
      if (!wallets.any((w) => w.id == draft.walletId) ||
          (draft.destinationId != null &&
              !wallets.any((w) => w.id == draft.destinationId))) {
        throw ArgumentError('Wallet does not exist.');
      }
      final categories = await db.select(db.categories).get();
      for (final item in draft.items) {
        if (!categories.any(
          (c) => c.id == item.categoryId && c.kind == draft.kind.name,
        )) {
          throw ArgumentError(
            'Choose a category matching the transaction type.',
          );
        }
      }
      await db
          .into(db.entries)
          .insert(
            EntriesCompanion.insert(
              id: id,
              kind: draft.kind.name,
              walletId: draft.walletId,
              destinationId: Value(draft.destinationId),
              amount: draft.amount,
              title: draft.title.trim(),
              occurredAt: draft.occurredAt.toUtc().millisecondsSinceEpoch,
              createdAt: now,
            ),
          );
      for (final item in draft.items) {
        await db
            .into(db.entryItems)
            .insert(
              EntryItemsCompanion.insert(
                id: _uuid.v4(),
                entryId: id,
                name: item.name.trim(),
                amount: item.amount,
                categoryId: item.categoryId,
              ),
            );
      }
      await db
          .into(db.localChanges)
          .insert(
            LocalChangesCompanion.insert(
              mutationId: _uuid.v4(),
              entityId: id,
              operation: 'create',
              createdAt: now,
            ),
          );
    });
    return id;
  }

  Future<void> delete(String id) => db.transaction(() async {
    final now = DateTime.now().toUtc().millisecondsSinceEpoch;
    final changed =
        await (db.update(db.entries)
              ..where((e) => e.id.equals(id) & e.deletedAt.isNull()))
            .write(EntriesCompanion(deletedAt: Value(now)));
    if (changed > 0) {
      await db
          .into(db.localChanges)
          .insert(
            LocalChangesCompanion.insert(
              mutationId: _uuid.v4(),
              entityId: id,
              operation: 'delete',
              createdAt: now,
            ),
          );
    }
  });
}
