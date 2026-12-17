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
      expect(setting.value, '3');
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
      addTearDown(() async {
        print('TOUR: teardown begin');
        await tester.pumpWidget(const SizedBox.shrink());
        // Drift defers cancelled stream cleanup with zero-duration timers.
        await tester.pump(Duration.zero);
        await tester.runAsync(
          () => db.close().timeout(const Duration(seconds: 5)),
        );
        print('TOUR: teardown complete');
      });
      print('TOUR: loading snapshot');
      final data = await tester.runAsync(
        () =>
            LedgerRepository(db)
                .watch()
                .first
                .timeout(const Duration(seconds: 5)),
      );
      print('TOUR: snapshot loaded');
      final completion = _TourCompletionRepository(db);
      tester.view.physicalSize = const Size(390, 900);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);
      print('TOUR: mounting app');
      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            databaseProvider.overrideWithValue(db),
            preferencesRepositoryProvider.overrideWithValue(completion),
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
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 300));
      print('TOUR: coach mounted');
      expect(find.byKey(const ValueKey('walkthrough-coach')), findsOneWidget);
      expect(find.byKey(const ValueKey('keypad-amount')), findsOneWidget);
      await tester.tap(find.byKey(const ValueKey('onboarding-next')));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 300));
      await tester.tap(find.byKey(const ValueKey('key-5')));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 300));
      final amount = tester
          .widget<Text>(find.byKey(const ValueKey('keypad-amount')))
          .data;
      expect(amount, contains('5'));
      expect(find.textContaining('Tap − / +'), findsOneWidget);
      await tester.tap(find.byKey(const ValueKey('onboarding-skip')));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 300));
      print('TOUR: skip dispatched');
      expect(completion.calls, 1);
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 300));
      expect(find.byKey(const ValueKey('walkthrough-coach')), findsNothing);
      expect(
        tester.widget<Text>(find.byKey(const ValueKey('keypad-amount'))).data,
        amount,
      );
      print('TOUR: checking records');
      expect(
        await tester.runAsync(
          () => db.select(db.entries).get().timeout(const Duration(seconds: 5)),
        ),
        isEmpty,
      );
      print('TOUR: records checked');
      expect(tester.takeException(), isNull);
      await tester.pumpWidget(const SizedBox.shrink());
      await tester.pump(Duration.zero);
      print('TOUR: body complete');
    },
    timeout: const Timeout(Duration(seconds: 45)),
  );

  test('only expected real actions advance; opening is not closing', () {
    final guide = WalkthroughController();
    addTearDown(guide.dispose);
    guide.start();
    guide.act('settings-opened');
    expect(guide.step, 0);
    guide.act('typed');
    expect(guide.step, 1);
    guide.act('typed');
    expect(guide.step, 1);
    guide.act('type-changed');
    expect(guide.step, 2);
    guide.act('wallet-opened');
    expect(guide.step, 2);
    expect(guide.opened, contains('wallet'));
    guide.act('wallet-closed');
    expect(guide.step, 3);
    guide.act('category-opened');
    guide.act('category-closed');
    expect(guide.step, 4);
    guide.act('money-opened');
    guide.act('money-closed');
    expect(guide.step, 5);
    guide.act('history-opened');
    expect(guide.step, 6);
    guide.act('settings-opened');
    expect(guide.finished, isTrue);
    guide.stop();
    guide.start();
    expect(guide.finished, isFalse);
    expect(guide.step, 0);
  });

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

// Repository persistence is covered by the real SQLite test above. Keep native
// IO out of the widget interaction's fake clock while observing the real tap.
class _TourCompletionRepository extends PreferencesRepository {
  _TourCompletionRepository(super.db);
  int calls = 0;
  @override
  Future<void> completeOnboarding() async {
    calls++;
  }
}
