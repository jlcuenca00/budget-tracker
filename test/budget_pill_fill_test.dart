import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:money_tracker/app/widgets/budget_pill_fill.dart';
import 'package:money_tracker/app/widgets/mode_summary.dart';
import 'package:money_tracker/app/widgets/rolling_amount.dart';
import 'package:money_tracker/core/budget_fill.dart';

Widget scene({
  bool quiet = false,
  bool income = false,
  bool editing = false,
  double preview = .6,
}) => MaterialApp(
  home: MediaQuery(
    data: MediaQueryData(disableAnimations: quiet),
    child: Center(
      child: SizedBox(
        width: 320,
        child: ModeSummary(
          income: income,
          editing: editing,
          amount: 6000,
          color: const Color(0xFFF3DCD6),
          height: 68,
          budgetFill: BudgetFillValues(.8, preview),
        ),
      ),
    ),
  ),
);

void main() {
  testWidgets('fill covers pill and updating it preserves number state', (
    tester,
  ) async {
    await tester.pumpWidget(scene());
    final number = tester.state(find.byType(RollingAmount));
    expect(
      tester.getSize(find.byKey(const ValueKey('budget-pill-fill'))),
      const Size(320, 68),
    );
    await tester.pumpWidget(scene(preview: .4));
    await tester.pump(const Duration(milliseconds: 150));
    expect(identical(number, tester.state(find.byType(RollingAmount))), isTrue);
    expect(tester.takeException(), isNull);
    await tester.pumpWidget(const SizedBox.shrink());
    await tester.pump();
    expect(tester.takeException(), isNull);
  });
  testWidgets('income and edit states have no expense fill', (tester) async {
    await tester.pumpWidget(scene(income: true));
    expect(find.byType(BudgetPillFill), findsNothing);
    await tester.pumpWidget(scene(editing: true));
    expect(find.byType(BudgetPillFill), findsNothing);
    await tester.pumpWidget(const SizedBox.shrink());
  });
  testWidgets('reduced motion leaves a static partial fill', (tester) async {
    await tester.pumpWidget(scene(quiet: true));
    await tester.pumpAndSettle();
    await tester.pumpWidget(scene(quiet: true, preview: .3));
    await tester.pumpAndSettle();
    expect(find.byType(BudgetPillFill), findsOneWidget);
    expect(tester.binding.hasScheduledFrame, isFalse);
    await tester.pumpWidget(const SizedBox.shrink());
  });
  testWidgets('top pill keeps its original trailing value alignment', (
    tester,
  ) async {
    await tester.pumpWidget(scene(quiet: true));
    await tester.pumpAndSettle();
    final label = tester.getRect(find.text('Spent today'));
    final fitted = tester.getRect(
      find
          .ancestor(
            of: find.byType(RollingAmount),
            matching: find.byType(FittedBox),
          )
          .first,
    );
    final pill = tester.getRect(find.byKey(const ValueKey('summary-pill')));
    expect(fitted.right, closeTo(pill.right - 18, 1));
    expect(label.left, closeTo(pill.left + 18, 1));
    await tester.pumpWidget(const SizedBox.shrink());
  });
}
