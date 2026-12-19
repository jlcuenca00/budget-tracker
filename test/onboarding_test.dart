import 'package:drift/native.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:money_tracker/app/providers.dart';
import 'package:money_tracker/features/ledger/data/database.dart';
import 'package:money_tracker/features/ledger/data/ledger_repository.dart';
import 'package:money_tracker/features/ledger/domain/budget.dart';
import 'package:money_tracker/features/ledger/data/preferences_repository.dart';
import 'package:money_tracker/features/onboarding/onboarding.dart';
import 'package:money_tracker/main.dart';

void main() {
  test(
    'overspend cue waits for an amount strictly above remaining allowance',
    () {
      final guide = WalkthroughController(practice: true);
      addTearDown(guide.dispose);
      guide.start();
      guide.go(7);
      guide.budgetRemaining = 1000;
      for (final amount in [1, 100, 999, 1000]) {
        guide.updateDraft(amount);
        expect(guide.overspendReady, isFalse);
        expect(guide.step, 7);
      }
      guide.updateDraft(1001);
      expect(guide.overspendReady, isTrue);
      guide.updateDraft(100);
      expect(guide.overspendReady, isFalse);
      guide.updateDraft(null);
      expect(guide.overspendReady, isFalse);
      guide.updateDraft(2000);
      expect(guide.step, 7);
      guide.act('budget-overspent');
      expect(guide.step, 8);
    },
  );

  testWidgets('completion welcomes without tour controls and fits normally', (
    tester,
  ) async {
    final guide = WalkthroughController(practice: true);
    addTearDown(guide.dispose);
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          walkthroughProvider.overrideWithValue(guide),
          preferencesProvider.overrideWith(
            (ref) =>
                Stream.value(const AppPreferences(onboardingCompleted: true)),
          ),
        ],
        child: MaterialApp(
          builder: (context, child) => WalkthroughHost(child: child!),
          home: const Scaffold(body: Text('Dashboard')),
        ),
      ),
    );
    await tester.pump();
    guide.start();
    guide.go(8);
    guide.act('budget-ended');
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 200));
    expect(find.textContaining('Welcome to Money Tracker.'), findsOneWidget);
    expect(find.text('Skip tour'), findsNothing);
    expect(find.text('9/9'), findsNothing);
    expect(find.textContaining('discarded'), findsNothing);
    expect(
      find.text('Continue to Money Tracker').hitTestable(),
      findsOneWidget,
    );
    expect(find.byType(ModalBarrier), findsWidgets);
    expect(tester.takeException(), isNull);
    await tester.pumpWidget(const SizedBox.shrink());
    await tester.pump();
  });

  testWidgets('host mounts without an anchor and keeps content interactive', (
    tester,
  ) async {
    final guide = WalkthroughController();
    addTearDown(guide.dispose);
    var taps = 0;
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          walkthroughProvider.overrideWithValue(guide),
          preferencesProvider.overrideWith(
            (ref) =>
                Stream.value(const AppPreferences(onboardingCompleted: true)),
          ),
        ],
        child: MaterialApp(
          builder: (context, child) => WalkthroughHost(child: child!),
          home: Scaffold(
            body: TextButton(
              onPressed: () => taps++,
              child: const Text('Open app'),
            ),
          ),
        ),
      ),
    );
    await tester.pump();
    expect(tester.takeException(), isNull);
    await tester.tap(find.text('Open app'));
    expect(taps, 1);
    guide.start();
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 200));
    expect(tester.takeException(), isNull);
    guide.stop();
    await tester.pumpWidget(const SizedBox.shrink());
    await tester.pump();
  });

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
        await tester.pumpWidget(const SizedBox.shrink());
        // Drift defers cancelled stream cleanup with zero-duration timers.
        await tester.pump(Duration.zero);
        await tester.runAsync(
          () => db.close().timeout(const Duration(seconds: 5)),
        );
      });
      final data = await tester.runAsync(
        () =>
            LedgerRepository(db)
                .watch()
                .first
                .timeout(const Duration(seconds: 5)),
      );
      final completion = _TourCompletionRepository(db);
      final guide = WalkthroughController();
      addTearDown(guide.dispose);
      tester.view.physicalSize = const Size(390, 900);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);
      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            databaseProvider.overrideWithValue(db),
            walkthroughProvider.overrideWithValue(guide),
            presetsProvider.overrideWith((ref) => Stream.value(const [])),
            budgetProvider.overrideWith(
              (ref) => Stream.value(BudgetBook(const [])),
            ),
            budgetClockProvider.overrideWith(
              (ref) => Stream.value(DateTime(2026, 12, 19)),
            ),
            preferencesRepositoryProvider.overrideWithValue(completion),
            ledgerProvider.overrideWith((ref) => Stream.value(data!)),
            preferencesProvider.overrideWith(
              (ref) => Stream.value(
                const AppPreferences(sound: false, haptics: false),
              ),
            ),
          ],
          child: MaterialApp(
            builder: (context, child) => WalkthroughHost(child: child!),
            home: const MoneyTrackerApp(showOnboarding: false),
          ),
        ),
      );
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 300));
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
      expect(find.text('Tap to switch transaction type.'), findsOneWidget);
      expect(guide.step, 1);
      await tester.tap(find.byKey(const ValueKey('onboarding-skip')));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 300));
      expect(completion.calls, 1);
      expect(guide.active, isFalse);
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 300));
      expect(find.byKey(const ValueKey('walkthrough-coach')), findsNothing);
      expect(
        tester.widget<Text>(find.byKey(const ValueKey('keypad-amount'))).data,
        amount,
      );
      expect(
        await tester.runAsync(
          () => db.select(db.entries).get().timeout(const Duration(seconds: 5)),
        ),
        isEmpty,
      );
      expect(tester.takeException(), isNull);
      await tester.pumpWidget(const SizedBox.shrink());
      await tester.pump(Duration.zero);
    },
    timeout: const Timeout(Duration(seconds: 45)),
  );

  test(
    'practice budget substeps do not replace committed completion events',
    () {
      final guide = WalkthroughController(practice: true);
      addTearDown(guide.dispose);
      guide.start();
      guide.go(5);
      guide.act('budget-amount-valid');
      expect(guide.budgetAmountValid, isTrue);
      guide.act('budget-picker-opened');
      expect(guide.budgetPickerOpen, isTrue);
      guide.act('budget-picker-closed');
      expect(guide.budgetPickerOpen, isFalse);
      expect(
        guide.budgetDatesReviewed,
        isFalse,
      ); // cancellation is not a choice
      guide.act('budget-dates-reviewed');
      expect(guide.budgetDatesReviewed, isTrue);
      expect(guide.step, 5);
      guide.act('budget-created');
      expect(guide.step, 6);
      guide.act('budget-ended');
      expect(guide.finished, isFalse);
      guide.act('budget-expense-recorded');
      expect(guide.step, 7);
      guide.act('budget-overspent');
      expect(guide.step, 8);
      guide.act('budget-ended');
      expect(guide.finished, isTrue);
      guide.start();
      expect(guide.budgetAmountValid, isFalse);
      expect(guide.budgetDatesReviewed, isFalse);
      expect(guide.budgetPickerOpen, isFalse);
    },
  );

  test(
    'practice cues track mode, draft, history and edit changes immediately',
    () {
      final guide = WalkthroughController(practice: true);
      addTearDown(guide.dispose);
      guide.start();
      guide.go(1);
      guide.act('mode-income');
      expect(guide.incomeSelected, isTrue);
      expect(guide.hasDraft, isFalse);
      guide.act('typed');
      expect(guide.hasDraft, isTrue);
      expect(guide.step, 1); // input is not a committed save
      guide.act('draft-empty');
      expect(guide.hasDraft, isFalse);
      guide.act('history-opened');
      expect(guide.historyVisible, isTrue);
      guide.act('edit-started');
      guide.act('history-closed');
      expect(guide.editingEntry, isTrue);
      expect(guide.editChanged, isFalse);
      guide.act('typed');
      expect(guide.editChanged, isTrue);
      guide.act('edit-cancelled');
      expect(guide.editingEntry, isFalse);
      guide.start();
      expect(guide.incomeSelected, isFalse);
      expect(guide.hasDraft, isFalse);
    },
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
