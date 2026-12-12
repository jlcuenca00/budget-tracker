import 'package:drift/drift.dart';
import 'package:uuid/uuid.dart';

import '../../../core/money.dart';
import '../domain/ledger.dart';
import 'database.dart';
import 'ledger_repository.dart';

/// Presets are local settings. Using one creates a normal, independent expense.
class PresetRepository {
  PresetRepository(this.db, this.ledger);
  final AppDatabase db;
  final LedgerRepository ledger;

  Stream<List<QuickExpensePreset>> watch() => (db.select(
    db.quickExpensePresets,
  )..orderBy([(p) => OrderingTerm.asc(p.name)])).watch();

  Future<void> save({
    String? id,
    required String name,
    required int amount,
    required String walletId,
    String? categoryId,
  }) async {
    if (name.trim().isEmpty ||
        name.trim().length > 60 ||
        amount <= 0 ||
        amount > Money.maxMinor) {
      throw ArgumentError('Enter a name and a positive amount.');
    }
    await db.transaction(() async {
      final wallet =
          await (db.select(db.wallets)
                ..where((w) => w.id.equals(walletId) & w.archived.equals(0)))
              .getSingleOrNull();
      final category = categoryId == null
          ? null
          : await (db.select(db.categories)..where(
                  (c) =>
                      c.id.equals(categoryId) &
                      c.kind.equals('expense') &
                      c.archived.equals(0),
                ))
                .getSingleOrNull();
      if (wallet == null || (categoryId != null && category == null)) {
        throw ArgumentError('Choose an existing wallet and expense category.');
      }
      final row = QuickExpensePresetsCompanion.insert(
        id: id ?? const Uuid().v4(),
        name: name.trim(),
        amount: amount,
        walletId: walletId,
        categoryId: Value(categoryId),
      );
      if (id == null) {
        await db.into(db.quickExpensePresets).insert(row);
      } else {
        final changed = await (db.update(
          db.quickExpensePresets,
        )..where((p) => p.id.equals(id))).write(row);
        if (changed != 1) throw StateError('Preset no longer exists.');
      }
    });
  }

  Future<void> remove(String id) =>
      (db.delete(db.quickExpensePresets)..where((p) => p.id.equals(id))).go();

  Future<String> use(String id, {DateTime? now}) async =>
      (await useWithDetails(id, now: now)).id;

  Future<({String id, QuickExpensePreset preset})> useWithDetails(
    String id, {
    DateTime? now,
  }) => db.transaction(() async {
    // Re-read rather than trusting a stale dashboard after an edit/removal.
    final preset = await (db.select(
      db.quickExpensePresets,
    )..where((p) => p.id.equals(id))).getSingleOrNull();
    if (preset == null) throw StateError('Preset no longer exists.');
    final entryId = await ledger.create(
      EntryDraft(
        kind: EntryKind.expense,
        walletId: preset.walletId,
        amount: preset.amount,
        title: preset.name,
        occurredAt: now ?? DateTime.now(),
        items: [
          SplitItem(
            name: preset.name,
            amount: preset.amount,
            categoryId: preset.categoryId,
          ),
        ],
      ),
    );
    return (id: entryId, preset: preset);
  });
}
