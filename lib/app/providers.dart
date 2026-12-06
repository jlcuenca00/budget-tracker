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
