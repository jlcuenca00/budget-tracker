import 'sketch_helpers.dart';

import 'package:drift/native.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:money_tracker/app/providers.dart';
import 'package:money_tracker/app/widgets/animated_money.dart';
import 'package:money_tracker/app/widgets/entry_indicators.dart';
import 'package:money_tracker/features/ledger/data/database.dart';
import 'package:money_tracker/features/ledger/data/ledger_repository.dart';
import 'package:money_tracker/features/ledger/domain/ledger.dart';
import 'package:money_tracker/main.dart';
import 'package:money_tracker/features/ledger/presentation/keypad_home.dart';
import 'package:money_tracker/features/ledger/data/preferences_repository.dart';

void main() {
  late AppDatabase db;
  late LedgerSnapshot snapshot;
  var closed = false;

  setUp(() async {
    closed = false;
    db = AppDatabase.forTesting(NativeDatabase.memory());
    await db
        .into(db.wallets)
        .insert(WalletsCompanion.insert(id: 'maya', name: 'Maya'));
    final repo = LedgerRepository(db);
    final now = DateTime.now();
    for (final entry in [
      EntryDraft(
        kind: EntryKind.income,
        walletId: 'cash',
        amount: 100000,
        title: 'Test income',
        occurredAt: now,
        items: [SplitItem(name: 'Income', amount: 100000)],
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

  tearDown(() async {
    if (!closed) await db.close();
  });

  Future<void> showDashboard(
    WidgetTester tester, {
    double width = 390,
    double scale = 1,
    bool reduceMotion = false,
    bool livePreferences = false,
    EdgeInsets safeInsets = EdgeInsets.zero,
  }) async {
    addTearDown(() async {
      await tester.pumpWidget(const SizedBox.shrink());
      await tester.pump(Duration.zero);
      await tester.runAsync(
        () => db.close().timeout(const Duration(seconds: 5)),
      );
    });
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
              padding: safeInsets,
              viewPadding: safeInsets,
              textScaler: TextScaler.linear(scale),
              disableAnimations: reduceMotion,
            ),
            child: child!,
          ),
          home: const MoneyTrackerApp(showOnboarding: false),
        ),
      ),
    );
    await tester.pumpAndSettle();
  }

  testWidgets(
    'summary arrows control expense/income and retain draft and wallet',
    (tester) async {
      await showDashboard(tester);
      expect(find.text('Spent today'), findsOneWidget);
      expect(
        find.byWidgetPredicate(
          (widget) =>
              widget is Semantics &&
              widget.properties.label == 'Spent today ₱150',
        ),
        findsOneWidget,
      );
      expect(find.byType(PageView), findsNothing);
      expect(find.byType(NavigationBar), findsNothing);
      await chooseWallet(tester, 'gcash');
      expect(find.byTooltip('Choose wallet: GCash'), findsOneWidget);
      await tester.tap(find.byKey(const ValueKey('key-5')));
      await tester.pumpAndSettle();
      expect(
        tester.widget<Text>(find.byKey(const ValueKey('keypad-amount'))).data,
        '5',
      );
      expect(
        find.byWidgetPredicate(
          (widget) =>
              widget is Semantics &&
              widget.properties.label == 'Spent today ₱155',
        ),
        findsOneWidget,
      );
      await chooseType(tester, 'income');
      await tester.pumpAndSettle();
      expect(find.text('Overall balance'), findsOneWidget);
      expect(find.byKey(const ValueKey('direct-parking')), findsNothing);
      expect(find.byTooltip('Add expense shortcut'), findsNothing);
      expect(
        find.byWidgetPredicate(
          (widget) =>
              widget is Semantics &&
              widget.properties.label == 'Overall balance ₱855',
        ),
        findsOneWidget,
      );
      expect(
        tester.widget<Text>(find.byKey(const ValueKey('keypad-amount'))).data,
        '5',
      );
      expect(find.byTooltip('Save income'), findsOneWidget);
      await tester.tap(find.byTooltip('Category'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('No category'));
      await tester.tap(find.byKey(const ValueKey('close-entry-details')));
      await tester.pumpAndSettle();
      expect(
        tester.widget<Text>(find.byKey(const ValueKey('keypad-amount'))).data,
        '5',
      );
    },
  );

  testWidgets(
    'history is drag-only, preserves draft, and cancelled drags recover',
    (tester) async {
      await showDashboard(tester);
      final handle = find.byKey(const ValueKey('history-handle'));
      await tester.tap(handle);
      await tester.pumpAndSettle();
      expect(find.byKey(const ValueKey('history-panel')), findsNothing);
      final partial = await tester.startGesture(tester.getCenter(handle));
      await partial.moveBy(const Offset(0, 70));
      await tester.pump();
      expect(
        tester
            .widget<Opacity>(find.byKey(const ValueKey('entry-reveal')))
            .opacity,
        inExclusiveRange(0, 1),
      );
      await partial.cancel();
      await tester.pumpAndSettle();
      expect(find.byKey(const ValueKey('history-panel')), findsNothing);
      await tester.tap(find.byKey(const ValueKey('key-5')));
      await tester.pumpAndSettle();
      final entryWidget = tester.widget(find.byType(KeypadHome));
      await openHistory(tester);
      expect(find.text('Recent transactions'), findsOneWidget);
      expect(find.textContaining('Move money'), findsOneWidget);
      expect(
        tester.getRect(find.byKey(ValueKey(snapshot.entries.first.id))).top,
        greaterThan(
          tester.getRect(find.byKey(ValueKey(snapshot.entries.last.id))).top,
        ),
      );
      final panel = tester.getRect(find.byKey(const ValueKey('pull-surface')));
      final top = tester.getRect(find.byKey(const ValueKey('entry-panel')));
      expect(panel.top, closeTo(0, 0.1));
      expect(panel.height, greaterThan(top.height));
      expect(
        tester
            .widget<Opacity>(find.byKey(const ValueKey('entry-reveal')))
            .opacity,
        0,
      );
      expect(find.byTooltip('Close transactions'), findsNothing);
      await tester.drag(
        find.byKey(const ValueKey('history-handle')),
        const Offset(0, -600),
      );
      await tester.pumpAndSettle();
      expect(find.byKey(const ValueKey('history-panel')), findsNothing);
      expect(
        tester.widget<Text>(find.byKey(const ValueKey('keypad-amount'))).data,
        '5',
      );
      await openHistory(tester);
      await tester.binding.handlePopRoute();
      await tester.pumpAndSettle();
      expect(find.byKey(const ValueKey('history-panel')), findsNothing);
      expect(
        identical(tester.widget(find.byType(KeypadHome)), entryWidget),
        isTrue,
      );
      expect(
        await tester.runAsync(() => db.select(db.entries).get()),
        hasLength(3),
      );
    },
  );

  testWidgets(
    'details immediately apply, outside tap and X close while preserving draft',
    (tester) async {
      await showDashboard(tester);
      await chooseWallet(tester, 'maya');
      await tester.tap(find.byKey(const ValueKey('key-5')));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const ValueKey('entry-category')));
      await tester.pumpAndSettle();
      await tester.ensureVisible(find.byKey(const ValueKey('pick-food')));
      await tester.tap(find.byKey(const ValueKey('pick-food')));
      await tester.tapAt(tester.getCenter(find.byKey(const ValueKey('key-9'))));
      await tester.pumpAndSettle();
      expect(find.byTooltip('Choose wallet: Maya'), findsOneWidget);
      expect(
        tester.widget<Text>(find.byKey(const ValueKey('keypad-amount'))).data,
        '5',
      );
      await tester.tap(find.byKey(const ValueKey('entry-category')));
      await tester.pumpAndSettle();
      expect(find.byKey(const ValueKey('pay-maya')), findsNothing);
      await tester.ensureVisible(find.byKey(const ValueKey('pick-food')));
      await tester.tap(find.byKey(const ValueKey('pick-food')));
      await tester.tap(find.byKey(const ValueKey('close-entry-details')));
      await tester.pumpAndSettle();
      await tester.runAsync(() => db.select(db.appSettings).get());
      expect(find.byTooltip('Choose wallet: Maya'), findsOneWidget);
      expect(find.byTooltip('Category: Food'), findsOneWidget);
      expect(
        tester.widget<Text>(find.byKey(const ValueKey('keypad-amount'))).data,
        '5',
      );
      await chooseType(tester, 'income');
      await tester.pumpAndSettle();
      expect(find.byTooltip('Category'), findsOneWidget);
    },
  );

  testWidgets(
    'details expand from right, keep close anchored and reverse on Back',
    (tester) async {
      await showDashboard(tester);
      await tester.tap(find.byKey(const ValueKey('key-1')));
      await tester.pumpAndSettle();
      final anchor = tester.getRect(
        find.byKey(const ValueKey('entry-category')),
      );
      await tester.tap(find.byKey(const ValueKey('entry-category')));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 60));
      final scale = find
          .ancestor(
            of: find.byKey(const ValueKey('entry-details-panel')),
            matching: find.byType(ScaleTransition),
          )
          .first;
      expect(
        tester.widget<ScaleTransition>(scale).scale.value,
        inExclusiveRange(0.08, 1),
      );
      await tester.pumpAndSettle();
      final panel = tester.getRect(
        find.byKey(const ValueKey('entry-details-panel')),
      );
      expect(
        panel.right,
        closeTo(374, 0.1),
      ); // 390px viewport, 16px safe gutter
      expect(panel.bottom, lessThan(anchor.top));
      expect(
        tester.getRect(find.byKey(const ValueKey('close-entry-details'))),
        anchor,
      );
      expect(find.text('Done'), findsNothing);
      await tester.binding.handlePopRoute();
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 60));
      expect(find.byKey(const ValueKey('entry-details-panel')), findsOneWidget);
      await tester.pumpAndSettle();
      expect(find.byKey(const ValueKey('entry-details-panel')), findsNothing);
      expect(find.byKey(const ValueKey('entry-category')), findsOneWidget);
    },
  );

  testWidgets('details scroll at large text with reduced motion', (
    tester,
  ) async {
    await showDashboard(tester, width: 320, scale: 2, reduceMotion: true);
    await tester.ensureVisible(find.byKey(const ValueKey('key-1')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('key-1')));
    await tester.pumpAndSettle();
    await tester.ensureVisible(find.byKey(const ValueKey('entry-category')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('entry-category')));
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
    await tester.ensureVisible(find.byKey(const ValueKey('pick-food')));
    await tester.tap(find.byKey(const ValueKey('pick-food')));
    await tester.pump();
    expect(
      tester
          .widget<ChoiceChip>(find.byKey(const ValueKey('pick-food')))
          .selected,
      isTrue,
    );
    await tester.tap(find.byKey(const ValueKey('close-entry-details')));
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
  });

  testWidgets(
    'wallet and tag appear only with a draft and hide after clearing',
    (tester) async {
      await showDashboard(tester);
      bool visible() =>
          tester.widget<EntryIndicators>(find.byType(EntryIndicators)).visible;
      expect(visible(), isFalse);
      await tester.tap(find.byKey(const ValueKey('key-1')));
      await tester.pumpAndSettle();
      expect(visible(), isTrue);
      await tester.tap(find.byKey(const ValueKey('key-backspace')));
      await tester.pumpAndSettle();
      expect(visible(), isFalse);
      await tester.tap(find.byKey(const ValueKey('key-.')));
      await tester.pumpAndSettle();
      expect(visible(), isTrue);
    },
  );

  testWidgets(
    'entry content travels with handle and finishes fading before history appears',
    (tester) async {
      await showDashboard(tester);
      final amount = find.byKey(const ValueKey('keypad-amount'));
      final drag = await tester.startGesture(tester.getCenter(amount));
      await drag.moveBy(const Offset(0, 24));
      await tester.pump();
      final amountTop = tester
          .getRect(find.byKey(const ValueKey('keypad-amount')))
          .top;
      final edge = tester
          .getRect(find.byKey(const ValueKey('pull-surface')))
          .bottom;
      await drag.moveBy(const Offset(0, 40));
      await tester.pump();
      expect(
        tester.getRect(find.byKey(const ValueKey('keypad-amount'))).top,
        closeTo(amountTop + 40, 0.1),
      );
      expect(
        tester.getRect(find.byKey(const ValueKey('pull-surface'))).bottom,
        closeTo(edge + 40, 0.1),
      );
      for (var i = 0; i < 5; i++) {
        await drag.moveBy(const Offset(0, 30));
        await tester.pump();
        final entry = tester
            .widget<Opacity>(find.byKey(const ValueKey('entry-reveal')))
            .opacity;
        final history = tester
            .widget<Opacity>(find.byKey(const ValueKey('history-reveal')))
            .opacity;
        expect(entry == 0 || history == 0, isTrue);
      }
      await drag.cancel();
      await tester.pumpAndSettle();
    },
  );

  testWidgets(
    'mode changes coordinated palette and sign while retaining brightness, amount and ledger',
    (tester) async {
      await showDashboard(tester);
      await tester.tap(find.byKey(const ValueKey('key-5')));
      await tester.pumpAndSettle();
      Color panel() =>
          (tester
                      .widget<AnimatedContainer>(
                        find.byKey(const ValueKey('entry-panel')),
                      )
                      .decoration!
                  as BoxDecoration)
              .color!;
      Color keyColor() => tester
          .widget<FilledButton>(find.byKey(const ValueKey('key-7')))
          .style!
          .backgroundColor!
          .resolve({})!;
      final beforePanel = panel();
      final beforeKey = keyColor();
      final brightness = Theme.of(
        tester.element(find.byKey(const ValueKey('key-7'))),
      ).brightness;
      await chooseType(tester, 'income');
      await tester.pumpAndSettle();
      expect(panel(), beforePanel);
      expect(keyColor(), beforeKey);
      expect(
        Theme.of(tester.element(find.byKey(const ValueKey('key-7'))))
            .brightness,
        brightness,
      );
      expect(
        tester.widget<Text>(find.byKey(const ValueKey('keypad-amount'))).data,
        '5',
      );
      expect(
        tester
            .widget<Text>(find.byKey(const ValueKey('keypad-amount')))
            .style!
            .fontSize,
        80,
      );
      await chooseType(tester, 'expense');
      await tester.pumpAndSettle();
      expect(panel(), beforePanel);
      expect(keyColor(), beforeKey);
      expect(
        tester.widget<Text>(find.byKey(const ValueKey('keypad-amount'))).data,
        '5',
      );
      expect(
        await tester.runAsync(() => db.select(db.entries).get()),
        hasLength(3),
      );
      expect(
        tester.getSize(find.byKey(const ValueKey('history-handle-line'))).width,
        36,
      );
    },
  );

  testWidgets(
    'entry respects system insets and expanded surface leaves 60px keypad',
    (tester) async {
      await showDashboard(
        tester,
        safeInsets: const EdgeInsets.only(top: 44, bottom: 24),
      );
      final background = tester.getRect(
        find.byKey(const ValueKey('entry-background')),
      );
      final summary = tester.getRect(
        find.byKey(const ValueKey('summary-pill')),
      );
      expect(background.top, 0);
      expect(summary.top, greaterThanOrEqualTo(44 + 24));
      expect(summary.height, 68);
      await openHistory(tester);
      final history = tester.getRect(
        find.byKey(const ValueKey('pull-surface')),
      );
      expect(history.top, background.top);
      expect(history.bottom, closeTo(background.bottom - 60, 0.1));
      expect(
        tester.getRect(find.byKey(const ValueKey('history-panel'))).top,
        greaterThanOrEqualTo(44),
      );
      await closeHistory(tester);
      await tester.pumpAndSettle();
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

  testWidgets(
    'finance opens a dedicated Insights sheet without redundant actions',
    (tester) async {
      await showDashboard(tester);
      await tester.tap(find.byKey(const ValueKey('open-finance')));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Insights').last);
      await tester.pumpAndSettle();
      expect(find.byKey(const ValueKey('insights-sheet')), findsOneWidget);
      expect(find.byTooltip('Add transaction'), findsNothing);
      await tester.tap(find.byTooltip('Previous month'));
      await tester.pumpAndSettle();
      await tester.binding.handlePopRoute();
      await tester.pumpAndSettle();
      expect(find.byKey(const ValueKey('finance-sheet')), findsOneWidget);
      await tester.binding.handlePopRoute();
      await tester.pumpAndSettle();
      expect(find.byKey(const ValueKey('keypad-amount')), findsOneWidget);
    },
  );

  testWidgets(
    'history supports amount wallet date search and clears all filters',
    (tester) async {
      await showDashboard(tester);
      await openSetup(tester);
      await Scrollable.ensureVisible(
        tester.element(find.text('Search transactions').last),
        alignment: .5,
      );
      await tester.pumpAndSettle();
      await tester.tap(find.text('Search transactions').last);
      await tester.pumpAndSettle();
      final field = find.byKey(const ValueKey('history-search'));
      await tester.enterText(field, '150.00 cash');
      await tester.pumpAndSettle();
      expect(find.textContaining('Lunch'), findsOneWidget);
      expect(find.textContaining('Move money'), findsNothing);
      await tester.enterText(field, '1999-01-01');
      await tester.pumpAndSettle();
      expect(find.text('No matching transactions'), findsOneWidget);
      await tester.tap(find.text('Clear all'));
      await tester.pumpAndSettle();
      expect(find.textContaining('Move money'), findsOneWidget);

      expect(tester.widget<TextField>(field).controller!.text, isEmpty);
      final date = DateTime.now();
      final iso =
          '${date.year}-${date.month.toString().padLeft(2, '0')}-${date.day.toString().padLeft(2, '0')}';
      await tester.enterText(field, iso);
      await tester.pumpAndSettle();
      expect(find.textContaining('Lunch'), findsOneWidget);
      expect(tester.takeException(), isNull);
    },
  );

  for (final width in [320.0, 390.0, 1440.0]) {
    testWidgets('dashboard handles 200% text and reduced motion at $width', (
      tester,
    ) async {
      await showDashboard(tester, width: width, scale: 2, reduceMotion: true);
      await chooseType(tester, 'income');
      await tester.pumpAndSettle();
      expect(
        find.byWidgetPredicate(
          (widget) =>
              widget is Semantics &&
              widget.properties.label == 'Overall balance ₱850',
        ),
        findsOneWidget,
      );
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
        find
            .byWidgetPredicate(
              (w) => w is Scrollable && w.axisDirection == AxisDirection.down,
            )
            .first,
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
      expect(find.text('₱850'), findsOneWidget);
      expect(find.text('₱1,000'), findsNothing);
      await amount(-12345, true);
      await tester.pump();
      expect(find.text('−₱123.45'), findsOneWidget);
      expect(find.byType(AnimatedSwitcher), findsNothing);
      expect(tester.takeException(), isNull);
    },
  );
  testWidgets(
    'left swipe deletes immediately and Undo restores the same record',
    (tester) async {
      await showDashboard(tester);
      await openHistory(tester);
      final entry = snapshot.entries.firstWhere((e) => e.title == 'Lunch');
      await tester.drag(
        find.byKey(ValueKey('swipe-${entry.id}-0')),
        const Offset(-340, 0),
      );
      await tester.pumpAndSettle();
      final result = await tester.runAsync(
        () =>
            LedgerRepository(db)
                .watch()
                .firstWhere((s) => !s.entries.any((e) => e.id == entry.id))
                .timeout(const Duration(seconds: 5)),
      );
      await tester.pumpAndSettle();
      expect(result!.entries.any((e) => e.id == entry.id), isFalse);
      expect(find.text('Delete transaction?'), findsNothing);
      expect(find.text('Transaction deleted'), findsOneWidget);
      await tester.tap(find.text('Undo'));
      final restored = await tester.runAsync(
        () =>
            LedgerRepository(db)
                .watch()
                .firstWhere((s) => s.entries.any((e) => e.id == entry.id))
                .timeout(const Duration(seconds: 5)),
      );
      expect(
        restored!.entries.singleWhere((e) => e.id == entry.id).amount,
        entry.amount,
      );

      expect(tester.takeException(), isNull);
    },
  );
  testWidgets('rapid deletions replace Undo and the single message times out', (
    tester,
  ) async {
    await showDashboard(tester);
    await openHistory(tester);
    final removed = <String>{};
    for (final entry in snapshot.entries) {
      await tester.drag(
        find.byKey(ValueKey('swipe-${entry.id}-0')),
        const Offset(-340, 0),
      );
      // Dismissible must finish its outgoing frames before confirmDismiss writes.
      await tester.pumpAndSettle();
      removed.add(entry.id);
      await tester.runAsync(
        () => LedgerRepository(db)
            .watch()
            .firstWhere((s) => !s.entries.any((e) => removed.contains(e.id)))
            .timeout(const Duration(seconds: 5)),
      );
      await tester.pumpAndSettle();
      expect(find.byType(SnackBar), findsOneWidget);
      expect(tester.widget<SnackBar>(find.byType(SnackBar)).persist, isFalse);
    }
    await tester.pump(const Duration(seconds: 5));
    await tester.pumpAndSettle();
    expect(find.byType(SnackBar), findsNothing);
    await tester.pump(const Duration(seconds: 5));
    await tester.pumpAndSettle();
    expect(find.byType(SnackBar), findsNothing); // no queued older Undo
    expect(tester.takeException(), isNull);
  });
}
