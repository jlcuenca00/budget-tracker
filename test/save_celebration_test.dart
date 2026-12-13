import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:money_tracker/app/widgets/pixel_burst.dart';
import 'package:money_tracker/app/widgets/save_celebration.dart';

Widget scene({
  bool expense = true,
  bool income = false,
  bool quiet = false,
  int sequence = 1,
  VoidCallback? completed,
}) => MaterialApp(
  home: MediaQuery(
    data: MediaQueryData(disableAnimations: quiet),
    child: SizedBox(
      width: 390,
      height: 420,
      child: SaveCelebration(
        key: ValueKey(sequence),
        label: '₱5',
        income: income,
        expense: expense,
        amount: 500,
        reducedMotion: false,
        onCompleted: completed,
      ),
    ),
  ),
);

void main() {
  testWidgets('expense trial finishes once and removes its paint', (
    tester,
  ) async {
    var completed = 0;
    await tester.pumpWidget(scene(completed: () => completed++));
    expect(find.byType(ExpenseConfetti), findsOneWidget);
    expect(find.byType(PixelBurst), findsNothing);
    await tester.pump(const Duration(milliseconds: 750));
    expect(completed, 0);
    await tester.pump(const Duration(milliseconds: 800));
    expect(completed, 1);
    expect(find.byKey(const ValueKey('expense-confetti-canvas')), findsNothing);
    await tester.pump(const Duration(seconds: 1));
    expect(completed, 1);
  });
  testWidgets('income transfer and reduced motion retain original feedback', (
    tester,
  ) async {
    for (final mode in [
      (false, true, false),
      (false, false, false),
      (true, false, true),
    ]) {
      await tester.pumpWidget(
        scene(expense: mode.$1, income: mode.$2, quiet: mode.$3),
      );
      expect(find.byType(ExpenseConfetti), findsNothing);
      expect(find.byType(PixelBurst), findsOneWidget);
      await tester.pumpWidget(const SizedBox.shrink());
    }
  });
  testWidgets('rapid replacement disposes the old burst without queuing', (
    tester,
  ) async {
    var completed = 0;
    await tester.pumpWidget(scene(completed: () => completed++));
    await tester.pump(const Duration(milliseconds: 200));
    await tester.pumpWidget(scene(sequence: 2, completed: () => completed++));
    expect(find.byType(ExpenseConfetti), findsOneWidget);
    await tester.pump(const Duration(milliseconds: 1400));
    expect(completed, 0);
    await tester.pump(const Duration(milliseconds: 200));
    expect(completed, 1);
    expect(tester.takeException(), isNull);
  });
}
