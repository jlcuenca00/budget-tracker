import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:money_tracker/app/providers.dart';
import 'package:money_tracker/features/ledger/data/database.dart';
import 'package:money_tracker/features/ledger/data/ledger_repository.dart';
import 'package:money_tracker/features/ledger/data/preferences_repository.dart';
import 'package:money_tracker/features/ledger/domain/ledger.dart';
import 'package:money_tracker/features/ledger/presentation/keypad_home.dart';

void main() {
  for (final scenario in ['cancel', 'save', 'failure']) {
    final save = scenario == 'save';
    final fail = scenario == 'failure';
    testWidgets(
      '$scenario keypad edit preserves records and restores the correct entry state',
      (tester) async {
        tester.view.physicalSize = const Size(393, 850);
        tester.view.devicePixelRatio = 1;
        addTearDown(tester.view.resetPhysicalSize);
        addTearDown(tester.view.resetDevicePixelRatio);
        final db = AppDatabase.forTesting(NativeDatabase.memory());
        addTearDown(() async {
          await tester.pumpWidget(const SizedBox.shrink());
          await tester.pump(Duration.zero);
          await tester.runAsync(
            () => db.close().timeout(const Duration(seconds: 5)),
          );
        });
        final repository = LedgerRepository(db);
        final date = DateTime(2026, 12, 1, 8, 23, 17);
        final snapshot = await tester.runAsync(() async {
          await repository.watch().first;
          await repository.create(
            EntryDraft(
              kind: EntryKind.expense,
              walletId: 'cash',
              amount: 500,
              title: 'Parking',
              occurredAt: date,
              items: const [SplitItem(name: 'Parking', amount: 500)],
            ),
          );
          return repository.watch().first;
        });
        final request = ValueNotifier<KeypadEditRequest?>(null);
        addTearDown(request.dispose);
        await tester.pumpWidget(
          ProviderScope(
            overrides: [
              databaseProvider.overrideWithValue(db),
              if (fail)
                ledgerRepositoryProvider.overrideWithValue(_FailingUpdates(db)),
              preferencesProvider.overrideWith(
                (_) => Stream.value(
                  const AppPreferences(sound: false, haptics: false),
                ),
              ),
            ],
            child: MaterialApp(
              home: Scaffold(
                body: KeypadHome(
                  data: snapshot!,
                  editRequest: request,
                  history: const Center(child: Text('History test marker')),
                ),
              ),
            ),
          ),
        );
        await tester.pumpAndSettle();
        for (final digit in ['4', '2']) {
          await tester.tap(find.byKey(ValueKey('key-$digit')));
          await tester.pump();
        }
        request.value = KeypadEditRequest(snapshot.entries.single, snapshot);
        await tester.pumpAndSettle();
        expect(
          find.byKey(const ValueKey('cancel-keypad-edit')),
          findsOneWidget,
        );
        expect(find.byTooltip('Add expense shortcut'), findsNothing);
        expect(find.byKey(const ValueKey('keypad-edit-note')), findsNothing);
        expect(find.text('Save changes'), findsNothing);
        expect(find.byKey(const ValueKey('keypad-save')), findsOneWidget);
        expect(find.byTooltip('Choose wallet: Cash'), findsOneWidget);
        expect(find.byKey(const ValueKey('keypad-edit-type')), findsOneWidget);
        await tester.longPress(find.byKey(const ValueKey('keypad-edit-type')));
        await tester.pumpAndSettle();
        expect(find.text('Expense'), findsWidgets);
        expect(find.text('Income'), findsOneWidget);
        expect(find.text('Transfer'), findsOneWidget);
        await tester.tap(find.byKey(const ValueKey('type-income')));
        await tester.pumpAndSettle();
        expect(find.byTooltip('Type: Income'), findsOneWidget);
        await tester.tap(find.byKey(const ValueKey('type-transfer')));
        await tester.pumpAndSettle();
        expect(find.text('From wallet'), findsOneWidget);
        expect(find.text('To wallet'), findsOneWidget);
        expect(find.byKey(const ValueKey('to-cash')), findsNothing);
        final destination = find.byKey(const ValueKey('to-gcash'));
        await tester.ensureVisible(destination);
        await tester.tap(destination);
        await tester.pumpAndSettle();
        final expense = find.byKey(const ValueKey('type-expense'));
        await tester.ensureVisible(expense);
        await tester.tap(expense);
        await tester.pumpAndSettle();
        await tester.tap(find.byKey(const ValueKey('close-entry-type')));
        await tester.pumpAndSettle();
        expect(find.byTooltip('Type: Expense'), findsOneWidget);
        final dateBounds = tester.getRect(
          find.byKey(const ValueKey('keypad-edit-date')),
        );
        final timeBounds = tester.getRect(
          find.byKey(const ValueKey('keypad-edit-time')),
        );
        expect(timeBounds.left - dateBounds.right, closeTo(4, 0.1));
        expect(timeBounds.right, greaterThan(350));
        await tester.longPress(find.byKey(const ValueKey('key-backspace')));
        await tester.tap(find.byKey(const ValueKey('key-9')));
        await tester.pumpAndSettle();
        if (fail) {
          await tester.tap(find.byTooltip('Save changes'));
          await tester.pumpAndSettle();
          expect(
            find.text(
              'Changes not saved. Your edits are still here. Try again.',
            ),
            findsOneWidget,
          );
          expect(
            find.byKey(const ValueKey('cancel-keypad-edit')),
            findsOneWidget,
          );
          expect(
            tester
                .widget<Text>(find.byKey(const ValueKey('keypad-amount')))
                .data,
            '9',
          );
          await tester.tap(find.byKey(const ValueKey('cancel-keypad-edit')));
        } else if (save) {
          await tester.tap(find.byTooltip('Save changes'));
          final updated = await tester.runAsync(
            () => repository
                .watch()
                .firstWhere((s) => s.entries.single.amount == 900)
                .timeout(const Duration(seconds: 5)),
          );
          expect(updated!.entries.single.id, snapshot.entries.single.id);
          expect(
            updated.entries.single.occurredAt,
            date.millisecondsSinceEpoch,
          );
          expect(updated.entries.single.walletId, 'cash');
          expect(updated.entries.single.title, 'Parking');
        } else {
          await tester.tap(find.byKey(const ValueKey('cancel-keypad-edit')));
        }
        await tester.pumpAndSettle();
        expect(request.value, isNull);
        expect(find.byKey(const ValueKey('cancel-keypad-edit')), findsNothing);
        await tester.pumpAndSettle();
        expect(
          tester.widget<Text>(find.byKey(const ValueKey('keypad-amount'))).data,
          save ? '42' : '',
        );
        await tester.tap(find.byKey(const ValueKey('key-3')));
        await tester.pump();
        expect(
          tester.widget<Text>(find.byKey(const ValueKey('keypad-amount'))).data,
          save ? '423' : '3',
        );
        expect(tester.takeException(), isNull);
        await tester.pumpWidget(const SizedBox.shrink());
        await tester.pump(Duration.zero);
      },
      timeout: const Timeout(Duration(seconds: 45)),
    );
  }
}

class _FailingUpdates extends LedgerRepository {
  _FailingUpdates(super.db);
  @override
  Future<void> update(String id, EntryDraft draft) async {
    throw StateError('Simulated write failure');
  }
}
