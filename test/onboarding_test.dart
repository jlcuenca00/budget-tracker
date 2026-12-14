import 'package:drift/native.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:money_tracker/app/providers.dart';
import 'package:money_tracker/features/ledger/data/database.dart';
import 'package:money_tracker/features/ledger/data/ledger_repository.dart';
import 'package:money_tracker/features/ledger/data/preferences_repository.dart';
import 'package:money_tracker/features/onboarding/onboarding.dart';
import 'package:money_tracker/main.dart';

void main() {
  test(
    'completion records real-screen tour version without financial writes',
    () async {
      final db = AppDatabase.forTesting(NativeDatabase.memory());
      addTearDown(db.close);
      final store = PreferencesRepository(db);
      expect((await store.watch().first).onboardingCompleted, isFalse);
      await store.completeOnboarding();
      expect((await store.watch().first).onboardingCompleted, isTrue);
      expect((await db.select(db.entries).get()), isEmpty);
      final setting = (await db.select(db.appSettings).get()).singleWhere(
        (s) => s.key == 'onboarding_version',
      );
      expect(setting.value, '2');
    },
  );

  testWidgets('anchor is transparent without an app-level tour host', (
    tester,
  ) async {
    var taps = 0;
    await tester.pumpWidget(
      MaterialApp(
        home: WalkthroughTarget(
          id: 'test',
          child: TextButton(
            onPressed: () => taps++,
            child: const Text('Real control'),
          ),
        ),
      ),
    );
    await tester.tap(find.text('Real control'));
    expect(taps, 1);
  });

  testWidgets(
    'tour uses the actual keypad and Skip preserves unfinished input',
    (tester) async {
      final db = AppDatabase.forTesting(NativeDatabase.memory());
      addTearDown(db.close);
      final data = await tester.runAsync(
        () => LedgerRepository(db).watch().first,
      );
      tester.view.physicalSize = const Size(390, 900);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);
      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            databaseProvider.overrideWithValue(db),
            ledgerProvider.overrideWith((ref) => Stream.value(data!)),
            preferencesProvider.overrideWith(
              (ref) => Stream.value(
                const AppPreferences(sound: false, haptics: false),
              ),
            ),
          ],
          child: const MoneyTrackerApp(),
        ),
      );
      await tester.pumpAndSettle();
      expect(find.byKey(const ValueKey('walkthrough-coach')), findsOneWidget);
      expect(find.byKey(const ValueKey('keypad-amount')), findsOneWidget);
      await tester.tap(find.byKey(const ValueKey('onboarding-next')));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const ValueKey('key-5')));
      await tester.pumpAndSettle();
      final amount = tester
          .widget<Text>(find.byKey(const ValueKey('keypad-amount')))
          .data;
      expect(amount, contains('5'));
      await tester.tap(find.byKey(const ValueKey('onboarding-skip')));
      await tester.runAsync(
        () =>
            PreferencesRepository(db)
                .watch()
                .firstWhere((p) => p.onboardingCompleted),
      );
      await tester.pumpAndSettle();
      expect(find.byKey(const ValueKey('walkthrough-coach')), findsNothing);
      expect(
        tester.widget<Text>(find.byKey(const ValueKey('keypad-amount'))).data,
        amount,
      );
      expect(await tester.runAsync(() => db.select(db.entries).get()), isEmpty);
      expect(tester.takeException(), isNull);
    },
  );

  test('replay resets guide only; stop does not keep hidden guide active', () {
    final guide = WalkthroughController();
    addTearDown(guide.dispose);
    guide.start();
    guide.go(4);
    guide.stop();
    expect(guide.active, isFalse);
    guide.start();
    expect(guide.active, isTrue);
    expect(guide.step, 0);
  });
}
