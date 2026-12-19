import 'package:drift/native.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:money_tracker/app/providers.dart';
import 'package:money_tracker/features/ledger/data/database.dart';
import 'package:money_tracker/features/ledger/data/budget_repository.dart';
import 'package:money_tracker/features/ledger/presentation/budget_panel.dart';
import 'package:money_tracker/features/ledger/domain/budget.dart';
import 'package:money_tracker/features/ledger/data/ledger_repository.dart';
import 'package:money_tracker/app/widgets/budget_pill_fill.dart';

void main() {
  testWidgets(
    'budget form validates without losing input then saves metadata',
    (tester) async {
      final db = AppDatabase.forTesting(NativeDatabase.memory());
      addTearDown(() async {
        await tester.pumpWidget(const SizedBox.shrink());
        await tester.pump(Duration.zero);
        await tester.runAsync(
          () => db.close().timeout(const Duration(seconds: 5)),
        );
      });
      await tester.pumpWidget(
        ProviderScope(
          overrides: [databaseProvider.overrideWithValue(db)],
          child: MaterialApp(
            home: Builder(
              builder: (context) => Scaffold(
                body: TextButton(
                  onPressed: () => showBudgetPanel(context),
                  child: const Text('Open budget'),
                ),
              ),
            ),
          ),
        ),
      );
      await tester.tap(find.text('Open budget'));
      await tester.pumpAndSettle();
      await tester.runAsync(() => BudgetRepository(db).read());
      await tester.pumpAndSettle();
      expect(find.byKey(const ValueKey('budget-overview')), findsOneWidget);
      expect(
        tester.getSize(find.byKey(const ValueKey('budget-overview'))).height,
        lessThan(
          tester.view.physicalSize.height / tester.view.devicePixelRatio * .72,
        ),
      );
      await tester.tap(find.byKey(const ValueKey('create-budget')));
      await tester.pumpAndSettle();
      expect(find.text('Unused allowance'), findsNothing);
      expect(find.text('Carry into today'), findsNothing);
      expect(find.text('Previous values'), findsNothing);
      expect(find.byKey(const ValueKey('budget-per-day')), findsOneWidget);
      expect(
        tester
            .widget<TextField>(find.byKey(const ValueKey('budget-amount')))
            .decoration!
            .prefixText,
        isNull,
      );
      final amountField = tester.widget<TextField>(
        find.byKey(const ValueKey('budget-amount')),
      );
      expect(amountField.textAlign, TextAlign.center);
      expect(amountField.decoration!.filled, isFalse);
      expect(amountField.decoration!.border, InputBorder.none);
      expect(find.byKey(const ValueKey('budget-date-range')), findsOneWidget);
      expect(find.text('Apply budget'), findsOneWidget);
      await tester.tap(find.byKey(const ValueKey('budget-amount')));
      await tester.pump();
      final focusedAmount = tester.widget<TextField>(
        find.byKey(const ValueKey('budget-amount')),
      );
      expect(focusedAmount.decoration!.hintText, isNull);
      expect(focusedAmount.controller!.text, isEmpty);
      await tester.enterText(find.byKey(const ValueKey('budget-amount')), '0');
      await Scrollable.ensureVisible(
        tester.element(find.byKey(const ValueKey('save-budget'))),
        alignment: .5,
      );
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const ValueKey('save-budget')));
      await tester.pumpAndSettle();
      expect(
        find.text(
          'Enter an amount greater than zero and within the supported range.',
        ),
        findsOneWidget,
      );
      expect(
        tester
            .widget<TextField>(find.byKey(const ValueKey('budget-amount')))
            .controller!
            .text,
        '0',
      );
      await tester.enterText(
        find.byKey(const ValueKey('budget-amount')),
        '1000.05',
      );
      await Scrollable.ensureVisible(
        tester.element(find.byKey(const ValueKey('save-budget'))),
        alignment: .5,
      );
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const ValueKey('save-budget')));
      await tester.runAsync(
        () =>
            BudgetRepository(db)
                .watch()
                .firstWhere((book) => book.current != null)
                .timeout(const Duration(seconds: 5)),
      );
      await tester.pumpAndSettle();
      expect(find.byKey(const ValueKey('edit-budget')), findsOneWidget);
      expect(find.byType(BudgetOverview), findsOneWidget);
      expect(find.text('End budget'), findsOneWidget);
      expect(find.byKey(const ValueKey('budget-spent-card')), findsOneWidget);
      await tester.tap(find.byKey(const ValueKey('edit-budget')));
      await tester.pumpAndSettle();
      expect(
        tester
            .widget<TextField>(find.byKey(const ValueKey('budget-amount')))
            .controller!
            .text,
        '1000.05',
      );
      await tester.tap(find.byKey(const ValueKey('budget-editor-back')));
      await tester.pumpAndSettle();
      expect(find.byType(BudgetOverview), findsOneWidget);
      expect(await tester.runAsync(() => db.select(db.entries).get()), isEmpty);
    },
  );
  testWidgets('Budget shortcut has no down arrow', (tester) async {
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          budgetProvider.overrideWith((ref) => Stream.value(BudgetBook([]))),
        ],
        child: const MaterialApp(home: Scaffold(body: BudgetShortcut())),
      ),
    );
    await tester.pumpAndSettle();
    expect(
      tester
          .widget<ListTile>(find.byKey(const ValueKey('open-budget')))
          .trailing,
      isNull,
    );
  });
  testWidgets(
    'overview cards align and hero fills from period remainder only',
    (tester) async {
      final day = budgetDay(DateTime(2026, 12, 14));
      final plan = BudgetPlan(
        id: 'p',
        amount: 100000,
        start: day,
        end: day + 9,
        rollover: BudgetRollover.spread,
      );
      final progress = BudgetProgress.calculate(plan, [
        BudgetExpense('expense', 25000, day),
      ], budgetDate(day));
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: SingleChildScrollView(
              child: SizedBox(
                width: 360,
                child: BudgetOverview(progress: progress),
              ),
            ),
          ),
        ),
      );
      await tester.pump();
      expect(
        tester
            .getSize(find.byKey(const ValueKey('budget-starting-card')))
            .height,
        closeTo(
          tester.getSize(find.byKey(const ValueKey('budget-days-card'))).height,
          .01,
        ),
      );
      final fill = tester.widget<BudgetPillFill>(
        find.byKey(const ValueKey('budget-main-fill')),
      );
      expect(fill.values.saved, .75);
      expect(fill.values.preview, .75);
      expect(fill.values.hasDraft, isFalse);
      final hero = tester.getRect(
        find.byKey(const ValueKey('budget-spent-card')),
      );
      for (final key in ['budget-spent-amount', 'budget-spent-label']) {
        final text = find.byKey(ValueKey(key));
        expect(tester.widget<Text>(text).textAlign, TextAlign.center);
        expect(tester.getRect(text).center.dx, closeTo(hero.center.dx, 1));
      }
      expect(find.text('Left today'), findsNothing);
      expect(find.text('New daily'), findsNothing);
      await tester.pump(const Duration(milliseconds: 600));
      expect(tester.takeException(), isNull);
      await tester.pumpWidget(const SizedBox.shrink());
    },
  );
  testWidgets('archived budgets stay hidden before a new budget exists', (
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
    final snapshot = await tester.runAsync(
      () => LedgerRepository(db).watch().first,
    );
    final day = budgetDay(DateTime(2026, 12, 14));
    final archived = BudgetPlan(
      id: 'old',
      amount: 10000,
      start: day - 10,
      end: day - 1,
      rollover: BudgetRollover.spread,
      archived: true,
    );
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          budgetProvider.overrideWith(
            (ref) => Stream.value(BudgetBook([archived])),
          ),
          ledgerProvider.overrideWith((ref) => Stream.value(snapshot!)),
        ],
        child: const MaterialApp(home: Scaffold(body: BudgetPanel())),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.text('No budget yet'), findsOneWidget);
    expect(find.text('Past budgets'), findsNothing);
    await tester.pumpWidget(const SizedBox.shrink());
  });
}
