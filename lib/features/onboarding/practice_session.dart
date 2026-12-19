import 'package:drift/native.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../app/providers.dart';
import '../../main.dart';
import '../ledger/data/database.dart';
import '../ledger/data/ledger_repository.dart';
import '../ledger/data/budget_repository.dart';
import '../ledger/data/preferences_repository.dart';
import '../ledger/data/preset_repository.dart';
import '../ledger/data/lists_repository.dart';
import '../ledger/domain/ledger.dart';
import '../ledger/domain/budget.dart';
import 'onboarding.dart';

/// A new provider container prevents any inherited personal repository lookup.
Future<void> showPracticeSession(BuildContext context) async {
  final personal = ProviderScope.containerOf(context, listen: false);
  final preferences = personal.read(preferencesProvider).asData?.value;
  final store = personal.read(preferencesRepositoryProvider);
  final session = PracticeSession();
  final db = session.db;
  final container = session.container;
  try {
    final settings = PreferencesRepository(db);
    if (preferences != null) {
      await settings.setCurrency(preferences.currency);
      await settings.setTheme(preferences.theme);
      await settings.setSound(preferences.sound);
      await settings.setHaptics(preferences.haptics);
    }
    if (!context.mounted) return;
    final route = MaterialPageRoute<bool>(
      builder: (routeContext) => UncontrolledProviderScope(
        container: container,
        child: MoneyTrackerApp(
          onPracticeExit: () => Navigator.of(routeContext).pop(true),
        ),
      ),
    );
    final completed = await Navigator.of(
      context,
      rootNavigator: true,
    ).push(route);
    await route.completed;
    // Completion is the only personal write. Back/interruption do not mark done.
    if (completed == true) await store.completeOnboarding();
  } finally {
    await session.close();
  }
}

/// Owns all disposable state; never inherits a personal provider container.
class PracticeSession {
  PracticeSession() {
    db = AppDatabase.forTesting(NativeDatabase.memory());
    guide = WalkthroughController(practice: true);
    final ledger = _PracticeLedger(db, guide);
    final budget = _PracticeBudget(db, guide);
    container = ProviderContainer(
      overrides: [
        databaseProvider.overrideWithValue(db),
        walkthroughProvider.overrideWithValue(guide),
        ledgerRepositoryProvider.overrideWithValue(ledger),
        budgetRepositoryProvider.overrideWithValue(budget),
        preferencesRepositoryProvider.overrideWithValue(
          PreferencesRepository(db),
        ),
        presetRepositoryProvider.overrideWithValue(
          PresetRepository(db, ledger),
        ),
        listsRepositoryProvider.overrideWithValue(ListsRepository(db)),
      ],
    );
  }
  late final AppDatabase db;
  late final WalkthroughController guide;
  late final ProviderContainer container;
  bool _closed = false;
  Future<void> close() async {
    if (_closed) return;
    _closed = true;
    container.dispose();
    guide.dispose();
    await db.close();
  }
}

class _PracticeLedger extends LedgerRepository {
  _PracticeLedger(super.db, this.guide);
  final WalkthroughController guide;
  final _incomes = <String>{};
  final _expenses = <String>{};
  @override
  Future<String> create(EntryDraft draft) async {
    final id = await super.create(draft);
    if (draft.kind == EntryKind.income) _incomes.add(id);
    if (draft.kind == EntryKind.expense) _expenses.add(id);
    guide.act(
      draft.kind == EntryKind.income ? 'income-saved' : 'expense-saved',
    );
    if (draft.kind == EntryKind.expense && guide.step >= 6 && guide.step <= 7) {
      final plan = (await BudgetRepository(db).read()).current;
      if (plan != null) {
        final snapshot = await watch().first;
        final progress = BudgetProgress.calculate(plan, [
          for (final entry in snapshot.entries)
            BudgetExpense(
              entry.kind,
              entry.amount,
              budgetDay(DateTime.fromMillisecondsSinceEpoch(entry.occurredAt)),
            ),
        ], DateTime.now());
        guide.budgetRemaining = progress.todayRemaining;
        if (guide.step == 6) guide.act('budget-expense-recorded');
        if (progress.todayRemaining < 0) guide.act('budget-overspent');
      }
    }
    return id;
  }

  @override
  Future<void> update(String id, EntryDraft draft) async {
    await super.update(id, draft);
    if (_incomes.contains(id)) guide.act('edited');
  }

  @override
  Future<void> delete(String id) async {
    await super.delete(id);
    if (_expenses.contains(id)) guide.act('deleted');
  }

  @override
  Future<void> restore(String id) async {
    await super.restore(id);
    if (_expenses.contains(id)) guide.act('restored');
  }
}

class _PracticeBudget extends BudgetRepository {
  _PracticeBudget(super.db, this.guide);
  final WalkthroughController guide;
  @override
  Future<void> save(BudgetPlan plan, {required bool create}) async {
    await super.save(plan, create: create);
    if (create) guide.act('budget-created');
  }

  @override
  Future<void> archive(String id) async {
    await super.archive(id);
    guide.act('budget-ended');
  }
}
