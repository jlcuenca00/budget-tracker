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
  VoidCallback? tap,
}) => MaterialApp(
  home: MediaQuery(
    data: MediaQueryData(disableAnimations: quiet),
    child: Column(
      children: [
        SizedBox(
          height: 300,
          child: ClipRRect(
            borderRadius: BorderRadius.circular(40),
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
        TextButton(
          key: const ValueKey('underlay-action'),
          onPressed: tap ?? () {},
          child: const Text('Keypad'),
        ),
      ],
    ),
  ),
);

void main() {
  testWidgets('original and expense confetti coexist; finish once after both', (
    tester,
  ) async {
    var completed = 0;
    await tester.pumpWidget(scene(completed: () => completed++));
    await tester.pump();
    expect(find.byType(PaperConfetti), findsOneWidget);
    expect(find.byType(PixelBurst), findsOneWidget);
    expect(
      tester.widget<PaperConfetti>(find.byType(PaperConfetti)).income,
      isFalse,
    );
    await tester.pump(const Duration(milliseconds: 600));
    expect(completed, 0);
    await tester.pump(const Duration(milliseconds: 1000));
    expect(completed, 1);
    await tester.pump();
    expect(find.byKey(const ValueKey('save-confetti-canvas')), findsNothing);
    await tester.pump(const Duration(seconds: 1));
    expect(completed, 1);
  });
  testWidgets('income also composes; transfer and reduced motion stay quiet', (
    tester,
  ) async {
    await tester.pumpWidget(scene(expense: false, income: true));
    await tester.pump();
    expect(find.byType(PixelBurst), findsOneWidget);
    expect(
      tester.widget<PaperConfetti>(find.byType(PaperConfetti)).income,
      isTrue,
    );
    await tester.pumpWidget(const SizedBox.shrink());
    for (final mode in [
      (false, false, false),
      (true, false, true),
      (false, true, true),
    ]) {
      await tester.pumpWidget(
        scene(expense: mode.$1, income: mode.$2, quiet: mode.$3),
      );
      await tester.pump();
      expect(find.byType(PaperConfetti), findsNothing);
      expect(find.byType(PixelBurst), findsOneWidget);
      await tester.pumpWidget(const SizedBox.shrink());
    }
  });
  testWidgets(
    'viewport overlay escapes panel clip and passes touches through',
    (tester) async {
      var taps = 0;
      await tester.pumpWidget(scene(tap: () => taps++));
      await tester.pump();
      final paper = tester.widget<PaperConfetti>(find.byType(PaperConfetti));
      final viewport = tester.getRect(
        find.byKey(const ValueKey('save-confetti-canvas')),
      );
      expect(viewport.height, greaterThan(paper.anchor.height));
      await tester.tap(find.byKey(const ValueKey('underlay-action')));
      expect(taps, 1);
      await tester.pumpWidget(const SizedBox.shrink());
      expect(find.byType(PaperConfetti), findsNothing);
    },
  );
  testWidgets('rapid replacement removes the previous overlay and callback', (
    tester,
  ) async {
    var completed = 0;
    await tester.pumpWidget(scene(completed: () => completed++));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 200));
    await tester.pumpWidget(scene(sequence: 2, completed: () => completed++));
    await tester.pump();
    expect(find.byType(PaperConfetti), findsOneWidget);
    await tester.pump(const Duration(milliseconds: 1400));
    expect(completed, 0);
    await tester.pump(const Duration(milliseconds: 200));
    expect(completed, 1);
    expect(tester.takeException(), isNull);
  });
  testWidgets('disabling motion during a burst removes the overlay', (
    tester,
  ) async {
    await tester.pumpWidget(scene());
    await tester.pump();
    expect(find.byType(PaperConfetti), findsOneWidget);
    await tester.pump(const Duration(milliseconds: 100));
    await tester.pumpWidget(scene(quiet: true));
    await tester.pump();
    expect(find.byType(PaperConfetti), findsNothing);
    await tester.pumpWidget(const SizedBox.shrink());
    expect(tester.takeException(), isNull);
  });
}
