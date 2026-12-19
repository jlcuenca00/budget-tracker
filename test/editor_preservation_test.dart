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
  for (final combine in [false, true]) {
    testWidgets(
      'legacy breakdown only changes through explicit aggregate save (combine=$combine)',
      (tester) async {
        final db = AppDatabase.forTesting(NativeDatabase.memory());
        addTearDown(db.close);
        final repo = LedgerRepository(db);
        final date = DateTime(2026, 12, 6, 14, 52, 17);
        final snapshot = await tester.runAsync(() async {
          await repo.create(
            EntryDraft(
              kind: EntryKind.expense,
              walletId: 'cash',
              amount: 300,
              title: 'Two purchases',
              occurredAt: date,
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
        expect(find.text('Itemize transaction'), findsNothing);
        expect(find.text('Add item'), findsNothing);
        expect(
          find.byKey(const ValueKey('entry-editor-sheet')),
          findsOneWidget,
        );
        await tester.enterText(
          find.byKey(const ValueKey('entry-title')),
          'Renamed purchases',
        );
        if (combine) {
          await tester.enterText(
            find.byKey(const ValueKey('entry-amount')),
            '4.50',
          );
          await tester.pump();
          expect(find.textContaining('Combining replaces'), findsOneWidget);
        }
        await tester.tap(
          find.text(combine ? 'Combine & save' : 'Save changes'),
        );
        final saved = await tester.runAsync(() async {
          await db
              .select(db.localChanges)
              .watch()
              .firstWhere((rows) => rows.length == 2);
          return repo.watch().first;
        });
        await tester.pumpAndSettle();
        expect(saved!.entries.single.id, snapshot!.entries.single.id);
        expect(saved.entries.single.occurredAt, date.millisecondsSinceEpoch);
        if (combine) {
          expect(saved.items.length, 1);
          expect(saved.items.single.amount, 450);
          expect(saved.items.single.name, 'Renamed purchases');
          expect(saved.items.single.categoryId, isNull);
        } else {
          expect(
            saved.items.map((i) => '${i.name}:${i.categoryId}'),
            containsAll(['Lunch:food', 'Shirt:shopping']),
          );
          expect(saved.entries.single.amount, 300);
        }
        expect(tester.takeException(), isNull);
        await tester.pumpWidget(const SizedBox.shrink());
      },
    );
  }
}
