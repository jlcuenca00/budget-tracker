import 'dart:async';

import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:money_tracker/features/ledger/data/database.dart';
import 'package:money_tracker/features/ledger/data/preferences_repository.dart';

void main() {
  test('unrelated settings and equal writes do not emit preferences', () async {
    final db = AppDatabase.forTesting(NativeDatabase.memory());
    addTearDown(db.close);
    final store = PreferencesRepository(db);
    final seen = <AppPreferences>[];
    final initial = Completer<void>(),
        sound = Completer<void>(),
        wallet = Completer<void>();
    final subscription = store.watch().listen((value) {
      seen.add(value);
      if (!initial.isCompleted) initial.complete();
      if (!value.sound && !sound.isCompleted) sound.complete();
      if (value.walletId == 'cash' && !wallet.isCompleted) wallet.complete();
    });
    addTearDown(subscription.cancel);
    await initial.future;
    await db
        .into(db.appSettings)
        .insertOnConflictUpdate(
          AppSettingsCompanion.insert(
            key: 'unrelated_test_setting',
            value: 'value',
          ),
        );
    await store.setSound(false);
    await sound.future;
    await store.setSound(false);
    await store.setWallet('cash');
    await wallet.future;
    expect(seen.length, 3);
    expect(seen.last.sound, isFalse);
    expect(seen.last.walletId, 'cash');
  });
}
