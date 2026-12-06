import 'package:drift/native.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:money_tracker/app/providers.dart';
import 'package:money_tracker/features/ledger/data/database.dart';
import 'package:money_tracker/features/ledger/data/ledger_repository.dart';
import 'package:money_tracker/features/ledger/domain/ledger.dart';
import 'package:money_tracker/features/ledger/presentation/entry_editor.dart';

void main() {
  testWidgets(
    'itemization toggles preserve original split categories and names',
    (tester) async {
      final db = AppDatabase.forTesting(NativeDatabase.memory());
      addTearDown(db.close);
      final repo = LedgerRepository(db);
      final snapshot = await tester.runAsync(() async {
        await repo.create(
          EntryDraft(
            kind: EntryKind.expense,
            walletId: 'cash',
            amount: 300,
            title: 'Two purchases',
            occurredAt: DateTime(2026, 12, 6),
            items: const [
              SplitItem(name: 'Lunch', amount: 100, categoryId: 'food'),
              SplitItem(name: 'Shirt', amount: 200, categoryId: 'shopping'),
            ],
          ),
        );
        return repo.watch().first;
      });
      tester.view.physicalSize = const Size(500, 1200);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);
      await tester.pumpWidget(
        ProviderScope(
          overrides: [databaseProvider.overrideWithValue(db)],
          child: MaterialApp(
            home: Scaffold(
              body: Builder(
                builder: (context) => TextButton(
                  onPressed: () => showEntryEditor(
                    context,
                    snapshot!,
                    entry: snapshot.entries.single,
                  ),
                  child: const Text('Edit'),
                ),
              ),
            ),
          ),
        ),
      );
      await tester.tap(find.text('Edit'));
      await tester.pumpAndSettle();
      final toggle = find.widgetWithText(SwitchListTile, 'Itemize transaction');
      await tester.ensureVisible(toggle);
      await tester.tap(toggle);
      await tester.pumpAndSettle();
      await tester.tap(toggle);
      await tester.pumpAndSettle();
      await tester.ensureVisible(find.text('Save transaction'));
      await tester.tap(find.text('Save transaction'));
      final saved = await tester.runAsync(() async {
        await db
            .select(db.localChanges)
            .watch()
            .firstWhere((rows) => rows.length == 2);
        return repo.watch().first;
      });
      await tester.pumpAndSettle();
      expect(
        saved!.items.map((i) => '${i.name}:${i.categoryId}'),
        containsAll(['Lunch:food', 'Shirt:shopping']),
      );
      expect(saved.entries.single.amount, 300);
      expect(tester.takeException(), isNull);
    },
  );
}
