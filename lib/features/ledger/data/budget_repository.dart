import 'dart:convert';

import 'package:drift/drift.dart';

import '../domain/budget.dart';
import 'database.dart';

/// Spending plans are separate metadata, never ledger income or wallet writes.
class BudgetRepository {
  BudgetRepository(this.db);
  final AppDatabase db;
  static const storageKey = 'budget_book_v1';
  SimpleSelectStatement<AppSettings, AppSetting> _query() =>
      db.select(db.appSettings)..where((row) => row.key.equals(storageKey));
  BudgetBook _decode(AppSetting? row) => row == null
      ? BudgetBook([])
      : BudgetBook.fromJson(jsonDecode(row.value) as Map<String, dynamic>);
  Stream<BudgetBook> watch() => _query()
      .watchSingleOrNull()
      .distinct((a, b) => a?.value == b?.value)
      .map(_decode);
  Future<BudgetBook> read() async => _decode(await _query().getSingleOrNull());
  Future<void> save(BudgetPlan plan, {required bool create}) =>
      db.transaction(() async {
        final book = await read();
        if (create && book.plans.any((p) => p.id == plan.id)) {
          throw StateError('Budget already exists.');
        }
        if (!create && book.current?.id != plan.id) {
          throw StateError('Budget changed. Reopen it before editing.');
        }
        final plans = [
          for (final old in book.plans)
            if (create)
              old.archived ? old : old.archive()
            else if (old.id != plan.id)
              old,
          plan,
        ];
        await db
            .into(db.appSettings)
            .insertOnConflictUpdate(
              AppSettingsCompanion.insert(
                key: storageKey,
                value: jsonEncode(
                  BudgetBook(plans, rollover: book.rollover).toJson(),
                ),
              ),
            );
      });
  Future<void> archive(String id) => db.transaction(() async {
    final book = await read();
    if (book.current?.id != id) throw StateError('Budget changed. Reopen it.');
    await db
        .into(db.appSettings)
        .insertOnConflictUpdate(
          AppSettingsCompanion.insert(
            key: storageKey,
            value: jsonEncode(
              BudgetBook([
                for (final p in book.plans) p.id == id ? p.archive() : p,
              ], rollover: book.rollover).toJson(),
            ),
          ),
        );
  });
  Future<void> setRollover(BudgetRollover value) => db.transaction(() async {
    final book = await read();
    await db
        .into(db.appSettings)
        .insertOnConflictUpdate(
          AppSettingsCompanion.insert(
            key: storageKey,
            value: jsonEncode(BudgetBook(book.plans, rollover: value).toJson()),
          ),
        );
  });
}
