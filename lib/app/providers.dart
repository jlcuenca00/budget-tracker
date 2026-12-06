import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../features/ledger/data/database.dart';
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
