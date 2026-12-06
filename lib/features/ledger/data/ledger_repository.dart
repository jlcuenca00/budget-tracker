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

  List<Wallet> get activeWallets =>
      wallets.where((w) => w.archived == 0).toList();
  List<Category> get activeCategories =>
      categories.where((c) => c.archived == 0).toList();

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

  Future<Entry?> findActive(String id) => (db.select(
    db.entries,
  )..where((e) => e.id.equals(id) & e.deletedAt.isNull())).getSingleOrNull();

  Stream<LedgerSnapshot> watch() async* {
    final query = db.customSelect(
      'SELECT 1',
      readsFrom: {db.entries, db.entryItems, db.wallets, db.categories},
    );
    await for (final _ in query.watch()) {
      yield await db.transaction(
        () async => LedgerSnapshot(
          await db.select(db.wallets).get(),
          await db.select(db.categories).get(),
          await (db.select(db.entries)
                ..where((e) => e.deletedAt.isNull())
                ..orderBy([
                  (e) => OrderingTerm.desc(e.occurredAt),
                  (e) => OrderingTerm.desc(e.createdAt),
                ]))
              .get(),
          await (db.select(db.entryItems).join([
            innerJoin(
              db.entries,
              db.entries.id.equalsExp(db.entryItems.entryId) &
                  db.entries.deletedAt.isNull(),
            ),
          ])).map((row) => row.readTable(db.entryItems)).get(),
        ),
      );
    }
  }

  Future<void> _validateReferences(EntryDraft draft, {Entry? previous}) async {
    final wallets = await db.select(db.wallets).get();
    bool validWallet(String id) => wallets.any(
      (w) =>
          w.id == id &&
          (w.archived == 0 ||
              previous?.walletId == id ||
              previous?.destinationId == id),
    );
    if (!validWallet(draft.walletId) ||
        (draft.destinationId != null && !validWallet(draft.destinationId!))) {
      throw ArgumentError('Choose an active wallet.');
    }
    final categories = await db.select(db.categories).get();
    final oldItems = previous == null
        ? <EntryItem>[]
        : await (db.select(
            db.entryItems,
          )..where((i) => i.entryId.equals(previous.id))).get();
    for (final item in draft.items) {
      if (item.categoryId == null) continue;
      if (!categories.any(
        (c) =>
            c.id == item.categoryId &&
            c.kind == draft.kind.name &&
            (c.archived == 0 || oldItems.any((i) => i.categoryId == c.id)),
      )) {
        throw ArgumentError('Choose a category matching the transaction type.');
      }
    }
  }

  Future<void> update(String id, EntryDraft draft) => db.transaction(() async {
    draft.validate();
    final previous = await (db.select(
      db.entries,
    )..where((e) => e.id.equals(id) & e.deletedAt.isNull())).getSingleOrNull();
    if (previous == null) throw StateError('Transaction no longer exists.');
    await _validateReferences(draft, previous: previous);
    await (db.update(db.entries)..where((e) => e.id.equals(id))).write(
      EntriesCompanion(
        kind: Value(draft.kind.name),
        walletId: Value(draft.walletId),
        destinationId: Value(draft.destinationId),
        amount: Value(draft.amount),
        title: Value(draft.title.trim()),
        occurredAt: Value(draft.occurredAt.toUtc().millisecondsSinceEpoch),
      ),
    );
    await (db.delete(db.entryItems)..where((i) => i.entryId.equals(id))).go();
    await _writeItems(id, draft);
    await _restoreFundedWallets();
    await db
        .into(db.localChanges)
        .insert(
          LocalChangesCompanion.insert(
            mutationId: _uuid.v4(),
            entityId: id,
            operation: 'update',
            createdAt: DateTime.now().toUtc().millisecondsSinceEpoch,
          ),
        );
  });

  Future<void> _restoreFundedWallets() async {
    final hidden = await (db.select(
      db.wallets,
    )..where((w) => w.archived.equals(1))).get();
    if (hidden.isEmpty) return;
    final entries = await (db.select(
      db.entries,
    )..where((e) => e.deletedAt.isNull())).get();
    final snapshot = LedgerSnapshot([], [], entries, []);
    for (final wallet in hidden) {
      if (snapshot.balance(wallet.id) != 0) {
        await (db.update(db.wallets)..where((w) => w.id.equals(wallet.id)))
            .write(const WalletsCompanion(archived: Value(0)));
      }
    }
  }

  Future<void> _writeItems(String id, EntryDraft draft) async {
    for (final item in draft.items) {
      await db
          .into(db.entryItems)
          .insert(
            EntryItemsCompanion.insert(
              id: _uuid.v4(),
              entryId: id,
              name: item.name.trim(),
              amount: item.amount,
              categoryId: Value(item.categoryId),
            ),
          );
    }
  }

  Future<String> create(EntryDraft draft) async {
    draft.validate();
    final id = _uuid.v4();
    final now = DateTime.now().toUtc().millisecondsSinceEpoch;
    await db.transaction(() async {
      await _validateReferences(draft);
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
      await _writeItems(id, draft);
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

  /// Reinstates the same saved aggregate, retaining items and identity.
  Future<void> restore(String id) => db.transaction(() async {
    final existing = await (db.select(
      db.entries,
    )..where((e) => e.id.equals(id))).getSingleOrNull();
    if (existing == null) {
      throw StateError('Transaction no longer exists.');
    }
    final now = DateTime.now().toUtc().millisecondsSinceEpoch;
    final changed =
        await (db.update(db.entries)
              ..where((e) => e.id.equals(id) & e.deletedAt.isNotNull()))
            .write(const EntriesCompanion(deletedAt: Value(null)));
    if (changed > 0) {
      await _restoreFundedWallets();
      await db
          .into(db.localChanges)
          .insert(
            LocalChangesCompanion.insert(
              mutationId: _uuid.v4(),
              entityId: id,
              operation: 'update',
              createdAt: now,
            ),
          );
    }
  });

  Future<void> delete(String id) => db.transaction(() async {
    final now = DateTime.now().toUtc().millisecondsSinceEpoch;
    final changed =
        await (db.update(db.entries)
              ..where((e) => e.id.equals(id) & e.deletedAt.isNull()))
            .write(EntriesCompanion(deletedAt: Value(now)));
    if (changed > 0) {
      await _restoreFundedWallets();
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
