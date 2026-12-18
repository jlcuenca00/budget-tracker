import 'dart:async';

import 'package:drift/native.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:money_tracker/app/providers.dart';
import 'package:money_tracker/app/widgets/save_celebration.dart';
import 'package:money_tracker/features/ledger/data/database.dart';
import 'package:money_tracker/features/ledger/data/ledger_repository.dart';
import 'package:money_tracker/features/ledger/data/preferences_repository.dart';
import 'package:money_tracker/main.dart';

import 'sketch_helpers.dart';

void main() {
  testWidgets(
    'entry updates do not construct hidden history; visiting refreshes it',
    (tester) async {
      final db = AppDatabase.forTesting(NativeDatabase.memory());
      addTearDown(() async {
        await tester.pumpWidget(const SizedBox.shrink());
        await tester.pump(Duration.zero);
        await tester.runAsync(
          () => db.close().timeout(const Duration(seconds: 5)),
        );
      });
      final initial = await tester.runAsync(
        () => LedgerRepository(db).watch().first,
      );
      final updates = StreamController<LedgerSnapshot>.broadcast();
      addTearDown(updates.close);
      tester.view.physicalSize = const Size(390, 850);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);
      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            databaseProvider.overrideWithValue(db),
            ledgerProvider.overrideWith((ref) async* {
              yield initial!;
              yield* updates.stream;
            }),
            preferencesProvider.overrideWith(
              (ref) => Stream.value(
                const AppPreferences(sound: false, haptics: false),
              ),
            ),
          ],
          child: const MoneyTrackerApp(showOnboarding: false),
        ),
      );
      await tester.pumpAndSettle();
      final search = find.byKey(
        const ValueKey('history-search'),
        skipOffstage: false,
      );
      expect(search, findsNothing);
      final panelBeforeTyping = tester.widget(
        find.byKey(const ValueKey('entry-panel')),
      );
      await tester.tap(find.byKey(const ValueKey('key-5')));
      await tester.pump();
      expect(
        identical(
          panelBeforeTyping,
          tester.widget(find.byKey(const ValueKey('entry-panel'))),
        ),
        isTrue,
      );
      expect(
        tester.widget<Text>(find.byKey(const ValueKey('keypad-amount'))).data,
        '5',
      );
      final changed = LedgerSnapshot(initial!.wallets, initial.categories, [
        Entry(
          id: 'external',
          kind: 'income',
          walletId: 'cash',
          amount: 700,
          title: 'Fresh external entry',
          occurredAt: DateTime.now().millisecondsSinceEpoch,
          createdAt: DateTime.now().millisecondsSinceEpoch,
        ),
      ], []);
      updates.add(changed);
      await tester.pumpAndSettle();
      expect(search, findsNothing);
      expect(
        tester.widget<Text>(find.byKey(const ValueKey('keypad-amount'))).data,
        '5',
      );
      await openSetup(tester);
      await Scrollable.ensureVisible(
        tester.element(find.text('Search transactions').last),
        alignment: .5,
      );
      await tester.pumpAndSettle();
      await tester.tap(find.text('Search transactions').last);
      await tester.pumpAndSettle();
      expect(search, findsOneWidget);
      expect(find.textContaining('Fresh external entry'), findsOneWidget);
      await tester.tap(find.byTooltip('Back'));
      await tester.pumpAndSettle();
      expect(
        tester.widget<Text>(find.byKey(const ValueKey('keypad-amount'))).data,
        '5',
      );
      await tester.pumpWidget(const SizedBox.shrink());
    },
  );
  testWidgets('starting the committed burst retains the keypad widget tree', (
    tester,
  ) async {
    final db = AppDatabase.forTesting(NativeDatabase.memory());
    addTearDown(() async {
      await tester.pumpWidget(const SizedBox.shrink());
      await tester.pump(Duration.zero);
      await tester.runAsync(
        () => db.close().timeout(const Duration(seconds: 5)),
      );
    });
    final repository = LedgerRepository(db);
    final initial = await tester.runAsync(() => repository.watch().first);
    tester.view.physicalSize = const Size(390, 850);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          databaseProvider.overrideWithValue(db),
          ledgerProvider.overrideWith((ref) => Stream.value(initial!)),
          preferencesProvider.overrideWith(
            (ref) => Stream.value(
              const AppPreferences(sound: false, haptics: false),
            ),
          ),
        ],
        child: const MoneyTrackerApp(showOnboarding: false),
      ),
    );
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('key-5')));
    await tester.pumpAndSettle();
    final pointer = await tester.startGesture(
      tester.getCenter(find.byKey(const ValueKey('keypad-save'))),
    );
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 100));
    await pointer.up();
    await tester.runAsync(
      () => repository
          .watch()
          .firstWhere((data) => data.entries.length == 1)
          .timeout(const Duration(seconds: 5)),
    );
    await tester.pump();
    final panel = tester.widget(find.byKey(const ValueKey('entry-panel')));
    expect(find.byType(SaveCelebration), findsNothing);
    await tester.pump(const Duration(milliseconds: 160));
    expect(find.byType(SaveCelebration), findsOneWidget);
    expect(
      identical(
        tester.widget(find.byKey(const ValueKey('entry-panel'))),
        panel,
      ),
      isTrue,
    );
    await tester.pumpAndSettle();
    await tester.pumpWidget(const SizedBox.shrink());
  });
}
