import 'dart:io';

import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:money_tracker/features/ledger/data/database.dart';
import 'package:money_tracker/features/ledger/data/ledger_repository.dart';
import 'package:money_tracker/features/ledger/domain/ledger.dart';

void main() {
  test(
    'a closed database can be reopened with identical records and balances',
    () async {
      final directory = await Directory.systemTemp.createTemp('money-test-');
      final file = File('${directory.path}/ledger.sqlite');
      var db = AppDatabase.forTesting(NativeDatabase(file));
      try {
        await LedgerRepository(db).create(
          EntryDraft(
            kind: EntryKind.income,
            walletId: 'gcash',
            amount: 12345,
            title: 'Saved locally',
            occurredAt: DateTime(2026, 12, 6),
            items: [
              const SplitItem(
                name: 'Payment',
                amount: 12345,
                categoryId: 'salary',
              ),
            ],
          ),
        );
        await db.close();
        db = AppDatabase.forTesting(NativeDatabase(file));
        final snapshot = await LedgerRepository(db).watch().first;
        expect(snapshot.balance('gcash'), 12345);
        expect(snapshot.entries.single.title, 'Saved locally');
        expect(snapshot.items.single.amount, 12345);
        expect(snapshot.wallets.length, 3);
        expect(await db.select(db.localChanges).get(), hasLength(1));
      } finally {
        await db.close();
        await directory.delete(recursive: true);
      }
    },
  );
}
