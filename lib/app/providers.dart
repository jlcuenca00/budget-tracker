import 'dart:async';

import '../features/ledger/data/budget_repository.dart';
import '../features/ledger/domain/budget.dart';

import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../features/ledger/data/database.dart';
import '../features/ledger/data/preferences_repository.dart';
import '../features/ledger/data/lists_repository.dart';
import '../features/ledger/data/preset_repository.dart';
import '../features/ledger/data/ledger_repository.dart';

final databaseProvider = Provider<AppDatabase>((ref) {
  final database = AppDatabase();
  ref.onDispose(database.close);
  return database;
});

final ledgerRepositoryProvider = Provider<LedgerRepository>(
  (ref) => LedgerRepository(ref.watch(databaseProvider)),
);
final ledgerProvider = StreamProvider<LedgerSnapshot>(
  (ref) => ref.watch(ledgerRepositoryProvider).watch(),
);

final presetRepositoryProvider = Provider<PresetRepository>(
  (ref) => PresetRepository(
    ref.watch(databaseProvider),
    ref.watch(ledgerRepositoryProvider),
  ),
);
final presetsProvider = StreamProvider<List<QuickExpensePreset>>(
  (ref) => ref.watch(presetRepositoryProvider).watch(),
);

final preferencesRepositoryProvider = Provider<PreferencesRepository>(
  (ref) => PreferencesRepository(ref.watch(databaseProvider)),
);
final preferencesProvider = StreamProvider<AppPreferences>(
  (ref) => ref.watch(preferencesRepositoryProvider).watch(),
);
final listsRepositoryProvider = Provider<ListsRepository>(
  (ref) => ListsRepository(ref.watch(databaseProvider)),
);

final budgetRepositoryProvider = Provider<BudgetRepository>(
  (ref) => BudgetRepository(ref.watch(databaseProvider)),
);
final budgetProvider = StreamProvider<BudgetBook>(
  (ref) => ref.watch(budgetRepositoryProvider).watch(),
);

/// Refresh on the next local midnight; Home invalidates this on resume too.
final budgetClockProvider = StreamProvider<DateTime>((ref) {
  final clock = StreamController<DateTime>();
  Timer? timer;
  void tick() {
    final now = DateTime.now();
    clock.add(now);
    final midnight = DateTime(now.year, now.month, now.day + 1);
    timer = Timer(
      midnight.difference(now) + const Duration(milliseconds: 20),
      tick,
    );
  }

  tick();
  ref.onDispose(() {
    timer?.cancel();
    unawaited(clock.close());
  });
  return clock.stream;
});
