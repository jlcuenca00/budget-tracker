import 'dart:convert';
import 'dart:io';

import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:money_tracker/features/ledger/data/backup_repository.dart';
import 'package:money_tracker/features/ledger/data/database.dart';
import 'package:money_tracker/features/ledger/data/ledger_repository.dart';
import 'package:money_tracker/features/ledger/domain/ledger.dart';

void main() {
  test(
    'restore round trips the ledger and rolls back invalid replacements',
    () async {
      final source = AppDatabase.forTesting(NativeDatabase.memory());
      final target = AppDatabase.forTesting(NativeDatabase.memory());
      final directory = await Directory.systemTemp.createTemp('backup-test-');
      addTearDown(() async {
        await source.close();
        await target.close();
        await directory.delete(recursive: true);
      });

      final ledger = LedgerRepository(source);
      await ledger.create(
        EntryDraft(
          kind: EntryKind.expense,
          walletId: 'cash',
          amount: 125,
          title: '=test, "quoted"',
          occurredAt: DateTime.utc(2026, 12, 19),
          items: const [
            SplitItem(name: 'Food', amount: 125, categoryId: 'food'),
          ],
        ),
      );
      final sourceBackup = BackupRepository(source);
      final targetBackup = BackupRepository(target);
      final content = await sourceBackup.exportBackup();
      final original = await targetBackup.exportBackup();
      final recovery = File('${directory.path}/recovery.json');
      expect(await targetBackup.inspect(content), 1);
      await targetBackup.restore(content, recovery);
      expect(await recovery.readAsString(), original);
      expect(
        jsonDecode(await targetBackup.exportBackup()),
        jsonDecode(content),
      );
      expect(
        await sourceBackup.exportCsv(),
        contains('2026-12-19T00:00:00.000Z,expense,1.25'),
      );
      expect(await sourceBackup.exportCsv(), contains('""quoted""'));

      final invalid = jsonDecode(content) as Map<String, dynamic>;
      invalid['tables']['entry_items'][0]['amount'] = 100;
      final corrupt = jsonEncode(invalid);
      await expectLater(targetBackup.inspect(corrupt), throwsFormatException);
      await expectLater(
        targetBackup.restore(corrupt, recovery),
        throwsFormatException,
      );
      expect(
        jsonDecode(await targetBackup.exportBackup()),
        jsonDecode(content),
      );
    },
  );
}
