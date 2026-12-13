import 'package:drift/native.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:money_tracker/app/providers.dart';
import 'package:money_tracker/features/ledger/data/database.dart';
import 'package:money_tracker/features/ledger/data/budget_repository.dart';
import 'package:money_tracker/features/ledger/presentation/budget_panel.dart';

void main() {
  testWidgets(
    'budget form validates without losing input then saves metadata',
    (tester) async {
      final db = AppDatabase.forTesting(NativeDatabase.memory());
      addTearDown(db.close);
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
      await tester.enterText(find.byKey(const ValueKey('budget-amount')), '0');
      await tester.ensureVisible(find.byKey(const ValueKey('save-budget')));
      await tester.tap(find.byKey(const ValueKey('save-budget')));
      await tester.pumpAndSettle();
      expect(find.textContaining('greater than zero'), findsOneWidget);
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
      await tester.ensureVisible(find.byKey(const ValueKey('save-budget')));
      await tester.tap(find.byKey(const ValueKey('save-budget')));
      await tester.runAsync(
        () =>
            BudgetRepository(db)
                .watch()
                .firstWhere((book) => book.current != null)
                .timeout(const Duration(seconds: 5)),
      );
      await tester.pumpAndSettle();
      expect(find.text('Edit budget'), findsOneWidget);
      expect(await tester.runAsync(() => db.select(db.entries).get()), isEmpty);
    },
  );
}
