import 'sketch_helpers.dart';

import 'dart:async';

import 'package:drift/drift.dart' show Value;
import 'package:drift/native.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:money_tracker/app/providers.dart';
import 'package:money_tracker/features/ledger/data/database.dart';
import 'package:money_tracker/features/ledger/data/ledger_repository.dart';
import 'package:money_tracker/main.dart';
import 'package:money_tracker/features/ledger/data/preferences_repository.dart';

void main() {
  testWidgets(
    'one tap records and counts real expenses without save-action circles',
    (tester) async {
      final db = AppDatabase.forTesting(NativeDatabase.memory());
      final ledger = LedgerRepository(db);
      addTearDown(() async {
        await tester.pumpWidget(const SizedBox.shrink());
        await tester.pump(Duration.zero);
        await tester.runAsync(
          () => db.close().timeout(const Duration(seconds: 5)),
        );
      });
      final initial = await tester.runAsync(() async {
        await db
            .into(db.quickExpensePresets)
            .insert(
              QuickExpensePresetsCompanion.insert(
                id: 'parking',
                name: 'Parking',
                amount: 500,
                walletId: 'cash',
                categoryId: const Value('transport'),
              ),
            );
        return ledger.watch().first;
      });
      final updates = StreamController<LedgerSnapshot>.broadcast();
      addTearDown(updates.close);
      tester.view.physicalSize = const Size(390, 900);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);
      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            ledgerProvider.overrideWith((ref) async* {
              yield initial!;
              yield* updates.stream;
            }),
            databaseProvider.overrideWithValue(db),
            preferencesProvider.overrideWith(
              (ref) => Stream.value(
                const AppPreferences(sound: false, haptics: false),
              ),
            ),
          ],
          child: const MoneyTrackerApp(showOnboarding: false),
        ),
      );
      await tester.runAsync(() => ledger.watch().first);
      await tester.pumpAndSettle();
      // Allow the shortcuts' independent SQLite watch to deliver its first value.
      await tester.runAsync(() => db.select(db.quickExpensePresets).get());
      await tester.pumpAndSettle();
      await chooseWallet(tester, 'gcash');
      await tester.tap(find.byKey(const ValueKey('key-7')));
      await tester.pumpAndSettle();
      expect(find.byKey(const ValueKey('direct-parking')), findsOneWidget);
      final amount = find.byKey(const ValueKey('keypad-amount'));
      final amountTop = tester.getTopLeft(amount).dy;
      await tester.tap(
        find.descendant(
          of: find.byKey(const ValueKey('direct-parking')),
          matching: find.text('Parking'),
        ),
      );
      await tester.tap(find.byKey(const ValueKey('direct-parking')));
      final saved = await tester.runAsync(
        () => ledger
            .watch()
            .firstWhere((s) => s.entries.length == 1)
            .timeout(const Duration(seconds: 5)),
      );
      updates.add(saved!);
      await tester.pumpAndSettle();
      expect(saved.balance('cash'), -500);
      expect(tester.getTopLeft(amount).dy, closeTo(amountTop, 0.1));
      expect(find.byTooltip('Choose wallet: GCash'), findsOneWidget);
      expect(
        tester.widget<Text>(find.byKey(const ValueKey('keypad-amount'))).data,
        '7',
      );
      expect(saved.items.single.categoryId, 'transport');
      expect(
        find.byWidgetPredicate(
          (w) => w is Semantics && w.properties.label == 'Spent today ₱12',
        ),
        findsOneWidget,
      );
      await tester.tap(find.byKey(const ValueKey('direct-parking')));
      final twice = await tester.runAsync(
        () => ledger
            .watch()
            .firstWhere((s) => s.entries.length == 2)
            .timeout(const Duration(seconds: 5)),
      );
      await tester.pumpAndSettle();
      updates.add(twice!);
      await tester.pumpAndSettle();
      expect(
        find.byWidgetPredicate(
          (w) => w is Semantics && w.properties.label == 'Spent today ₱17',
        ),
        findsOneWidget,
      );
      expect(find.byTooltip('Undo'), findsNothing);
      expect(find.byTooltip('Redo'), findsNothing);
      expect(find.byTooltip('Edit last entry'), findsNothing);
      expect(find.byKey(const ValueKey('entry-recovery')), findsNothing);
      await openHistory(tester);
      expect(
        find.descendant(
          of: find.byKey(const ValueKey('history-panel')),
          matching: find.byKey(const ValueKey('entry-recovery')),
        ),
        findsNothing,
      );
      expect(tester.takeException(), isNull);
      await tester.pumpWidget(const SizedBox.shrink());
      await tester.pumpAndSettle();
    },
  );

  testWidgets(
    'shortcut editor validates then persists a new preset from the UI',
    (tester) async {
      final db = AppDatabase.forTesting(NativeDatabase.memory());
      addTearDown(() async {
        await tester.pumpWidget(const SizedBox.shrink());
        await tester.pump(Duration.zero);
        await tester.runAsync(
          () => db.close().timeout(const Duration(seconds: 5)),
        );
      });
      final snapshot = await tester.runAsync(
        () => LedgerRepository(db).watch().first,
      );
      final initialPresets = await tester.runAsync(
        () => db.select(db.quickExpensePresets).get(),
      );
      tester.view.physicalSize = const Size(390, 900);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);
      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            databaseProvider.overrideWithValue(db),
            preferencesProvider.overrideWith(
              (ref) => Stream.value(
                const AppPreferences(sound: false, haptics: false),
              ),
            ),
            presetsProvider.overrideWith(
              (ref) => Stream.value(initialPresets!),
            ),
            ledgerProvider.overrideWith((ref) => Stream.value(snapshot!)),
          ],
          child: const MoneyTrackerApp(showOnboarding: false),
        ),
      );
      await tester.pumpAndSettle();
      expect(initialPresets, isEmpty);
      await tester.tap(find.byTooltip('Add expense shortcut'));
      await tester.pumpAndSettle();
      expect(find.textContaining('Record an expense'), findsOneWidget);
      await tester.tap(find.text('Create shortcut'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Save shortcut'));
      await tester.pumpAndSettle();
      expect(find.textContaining('Use a name'), findsOneWidget);
      await tester.enterText(find.byKey(const ValueKey('preset-name')), 'Fuel');
      await tester.enterText(
        find.byKey(const ValueKey('preset-amount')),
        '100',
      );
      await tester.tap(find.text('Save shortcut'));
      final rows = await tester.runAsync(
        () => db
            .select(db.quickExpensePresets)
            .watch()
            .firstWhere((r) => r.length == 1)
            .timeout(const Duration(seconds: 5)),
      );
      await tester.pumpAndSettle();
      expect(rows!.firstWhere((r) => r.name == 'Fuel').amount, 10000);
      expect(
        (await tester.runAsync(() => db.select(db.entries).get())),
        isEmpty,
      );
      expect(tester.takeException(), isNull);
      await tester.pumpWidget(const SizedBox.shrink());
      await tester.pumpAndSettle();
    },
  );
}
