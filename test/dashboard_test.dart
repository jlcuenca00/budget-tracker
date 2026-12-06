import 'package:drift/native.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:money_tracker/app/providers.dart';
import 'package:money_tracker/app/widgets/animated_money.dart';
import 'package:money_tracker/features/ledger/data/database.dart';
import 'package:money_tracker/features/ledger/data/ledger_repository.dart';
import 'package:money_tracker/features/ledger/domain/ledger.dart';
import 'package:money_tracker/main.dart';
import 'package:money_tracker/features/ledger/presentation/keypad_home.dart';
import 'package:money_tracker/features/ledger/data/preferences_repository.dart';

void main() {
  late AppDatabase db;
  late LedgerSnapshot snapshot;

  setUp(() async {
    db = AppDatabase.forTesting(NativeDatabase.memory());
    final repo = LedgerRepository(db);
    final now = DateTime.now();
    for (final entry in [
      EntryDraft(
        kind: EntryKind.income,
        walletId: 'cash',
        amount: 100000,
        title: 'Test income',
        occurredAt: now,
        items: [
          SplitItem(name: 'Income', amount: 100000, categoryId: 'salary'),
        ],
      ),
      EntryDraft(
        kind: EntryKind.expense,
        walletId: 'cash',
        amount: 15000,
        title: 'Lunch',
        occurredAt: now,
        items: [SplitItem(name: 'Lunch', amount: 15000, categoryId: 'food')],
      ),
      EntryDraft(
        kind: EntryKind.transfer,
        walletId: 'cash',
        destinationId: 'gcash',
        amount: 20000,
        title: 'Move money',
        occurredAt: now,
      ),
    ]) {
      await repo.create(entry);
    }
    snapshot = await repo.watch().first;
  });
  tearDown(() => db.close());

  Future<void> showDashboard(
    WidgetTester tester, {
    double width = 390,
    double scale = 1,
    bool reduceMotion = false,
    bool livePreferences = false,
  }) async {
    tester.view.physicalSize = Size(width, 900);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          databaseProvider.overrideWithValue(db),
          if (!livePreferences)
            preferencesProvider.overrideWith(
              (ref) => Stream.value(
                const AppPreferences(sound: false, haptics: false),
              ),
            ),
          presetsProvider.overrideWith(
            (ref) => Stream.value([
              const QuickExpensePreset(
                id: 'parking',
                name: 'Parking',
                amount: 500,
                walletId: 'cash',
                categoryId: 'transport',
              ),
            ]),
          ),
          ledgerProvider.overrideWith((ref) => Stream.value(snapshot)),
        ],
        child: MaterialApp(
          builder: (context, child) => MediaQuery(
            data: MediaQuery.of(context).copyWith(
              textScaler: TextScaler.linear(scale),
              disableAnimations: reduceMotion,
            ),
            child: child!,
          ),
          home: const MoneyTrackerApp(),
        ),
      ),
    );
    await tester.pumpAndSettle();
  }

  testWidgets(
    'Home opens on amount entry with directly swappable wallets; reports remain in Insights',
    (tester) async {
      await showDashboard(tester);
      expect(find.byKey(const ValueKey('keypad-amount')), findsOneWidget);
      expect(find.text('₱850.00'), findsOneWidget);
      expect(find.text('Spending breakdown'), findsNothing);
      expect(find.byTooltip('Previous month'), findsNothing);
      await tester.tap(find.byTooltip('Change wallet'));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const ValueKey('pay-gcash')));
      await tester.pumpAndSettle();
      expect(
        tester.widget<Text>(find.byKey(const ValueKey('current-wallet'))).data,
        'GCash',
      );
      await tester.tap(find.byTooltip('Activity').last);
      await tester.pumpAndSettle();
      expect(find.text('Move money'), findsOneWidget);
      expect(find.textContaining('Cash → GCash'), findsOneWidget);
      await tester.tap(find.byTooltip('Insights').last);
      await tester.pumpAndSettle();
      expect(find.text('₱850.00'), findsOneWidget);
      await tester.tap(find.byTooltip('Previous month'));
      await tester.pumpAndSettle();
      expect(find.text('₱850.00'), findsOneWidget);
      expect(find.text('₱0.00'), findsWidgets);
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets(
    'swiping preserves typed input and dots navigate without a navbar',
    (tester) async {
      await showDashboard(tester);
      expect(find.byType(NavigationBar), findsNothing);
      expect(find.text('Add expense'), findsNothing);
      await tester.tap(find.byKey(const ValueKey('key-5')));
      await tester.pumpAndSettle();
      expect(find.text('−₱5'), findsOneWidget);
      final entryWidget = tester.widget(find.byType(KeypadHome));
      final pager = find.byType(PageView);
      await tester.drag(pager, const Offset(330, 0));
      await tester.pumpAndSettle();
      expect(find.text('Move money'), findsOneWidget);
      await tester.tap(find.byTooltip('Entry'));
      await tester.pumpAndSettle();
      expect(
        identical(tester.widget(find.byType(KeypadHome)), entryWidget),
        isTrue,
      );
      expect(find.text('−₱5'), findsOneWidget);
      await tester.tap(find.text('Income').first);
      await tester.pumpAndSettle();
      expect(find.text('+₱5'), findsOneWidget);
      expect(find.byTooltip('Save income'), findsOneWidget);
      await tester.tap(find.byTooltip('Choose category (optional)'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('No category'));
      await tester.pumpAndSettle();
      expect(find.text('+₱5'), findsOneWidget);
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets('entry controls meet Android tap target guidance', (
    tester,
  ) async {
    await showDashboard(tester);
    final semantics = tester.ensureSemantics();
    try {
      await expectLater(tester, meetsGuideline(androidTapTargetGuideline));
    } finally {
      semantics.dispose();
    }
  });

  testWidgets('navigation teaching can be dismissed and is persisted', (
    tester,
  ) async {
    await showDashboard(tester, livePreferences: true);
    await tester.runAsync(() => PreferencesRepository(db).watch().first);
    await tester.pumpAndSettle();
    expect(find.text('Swipe pages: Activity, Entry, Insights'), findsOneWidget);
    await tester.tap(find.byTooltip('Dismiss navigation hint'));
    final prefs = await tester.runAsync(
      () =>
          PreferencesRepository(db)
              .watch()
              .firstWhere((p) => p.navigationHintDismissed)
              .timeout(const Duration(seconds: 5)),
    );
    await tester.pumpAndSettle();
    expect(prefs!.navigationHintDismissed, isTrue);
    expect(find.text('Swipe pages: Activity, Entry, Insights'), findsNothing);
    await tester.pumpWidget(const SizedBox.shrink());
    await tester.pumpAndSettle();
  });

  testWidgets(
    'history supports amount wallet date search and clears all filters',
    (tester) async {
      await showDashboard(tester);
      await tester.tap(find.byTooltip('Activity'));
      await tester.pumpAndSettle();
      final field = find.byKey(const ValueKey('history-search'));
      await tester.enterText(field, '150.00 cash');
      await tester.pumpAndSettle();
      expect(find.text('Lunch'), findsOneWidget);
      expect(find.text('Move money'), findsNothing);
      await tester.enterText(field, '1999-01-01');
      await tester.pumpAndSettle();
      expect(find.text('No matching transactions.'), findsOneWidget);
      await tester.tap(find.text('Clear search and filters'));
      await tester.pumpAndSettle();
      expect(find.text('Move money'), findsOneWidget);
      expect(tester.widget<TextField>(field).controller!.text, isEmpty);
      final date = DateTime.now();
      final iso =
          '${date.year}-${date.month.toString().padLeft(2, '0')}-${date.day.toString().padLeft(2, '0')}';
      await tester.enterText(field, iso);
      await tester.pumpAndSettle();
      expect(find.text('Lunch'), findsOneWidget);
      expect(tester.takeException(), isNull);
    },
  );

  for (final width in [320.0, 390.0, 1440.0]) {
    testWidgets('dashboard handles 200% text and reduced motion at $width', (
      tester,
    ) async {
      await showDashboard(tester, width: width, scale: 2, reduceMotion: true);
      expect(find.text('₱850.00'), findsOneWidget);
      await tester.scrollUntilVisible(
        find.byKey(const ValueKey('keypad-save')),
        120,
        scrollable: find
            .byWidgetPredicate(
              (w) => w is Scrollable && w.axisDirection == AxisDirection.down,
            )
            .first,
      );
      expect(find.byKey(const ValueKey('keypad-save')), findsOneWidget);
      expect(tester.takeException(), isNull);
      // Scrolling exposes the rest of the layout at the larger text size.
      await tester.drag(
        find.byType(SingleChildScrollView).last,
        const Offset(0, -100),
      );
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
    });
  }

  testWidgets(
    'money settles on the exact amount and skips motion when requested',
    (tester) async {
      Future<void> amount(int value, bool reduce) => tester.pumpWidget(
        MaterialApp(
          home: MediaQuery(
            data: MediaQueryData(disableAnimations: reduce),
            child: AnimatedMoney(
              amount: value,
              style: const TextStyle(fontSize: 30),
            ),
          ),
        ),
      );
      await amount(100000, false);
      await amount(85000, false);
      await tester.pumpAndSettle();
      expect(find.text('₱850.00'), findsOneWidget);
      expect(find.text('₱1,000.00'), findsNothing);
      await amount(-12345, true);
      await tester.pump();
      expect(find.text('−₱123.45'), findsOneWidget);
      expect(find.byType(AnimatedSwitcher), findsNothing);
      expect(tester.takeException(), isNull);
    },
  );
}
