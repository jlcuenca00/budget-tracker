import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:money_tracker/app/widgets/entry_caret.dart';
import 'package:money_tracker/app/widgets/mode_summary.dart';

void main() {
  testWidgets(
    'caret blinks, resets when typing, pauses and respects reduced motion',
    (tester) async {
      Future<void> show(
        String revision, {
        bool active = true,
        bool reduced = false,
      }) => tester.pumpWidget(
        MaterialApp(
          home: MediaQuery(
            data: MediaQueryData(disableAnimations: reduced),
            child: EntryCaret(
              revision: revision,
              color: Colors.black,
              active: active,
            ),
          ),
        ),
      );
      Color ink() => tester
          .widget<ColoredBox>(find.byKey(const ValueKey('caret-ink')))
          .color;
      await show('1');
      expect(ink(), Colors.black);
      await tester.pump(const Duration(milliseconds: 500));
      expect(ink(), Colors.transparent);
      await show('12');
      expect(ink(), Colors.black);
      await show('12', active: false);
      await tester.pump(const Duration(seconds: 1));
      expect(ink(), Colors.transparent);
      await show('12', reduced: true);
      await tester.pump(const Duration(seconds: 1));
      expect(ink(), Colors.black);
      await tester.pumpWidget(const SizedBox());
    },
  );
  testWidgets('summary rolls amount digits separately from mode changes', (
    tester,
  ) async {
    Future<void> show(bool income, int amount, {bool reduced = false}) =>
        tester.pumpWidget(
          MaterialApp(
            home: MediaQuery(
              data: MediaQueryData(disableAnimations: reduced),
              child: ModeSummary(
                income: income,
                amount: amount,
                color: Colors.pink,
                height: 52,
              ),
            ),
          ),
        );
    double offset() => tester
        .widget<FractionalTranslation>(
          find
              .ancestor(
                of: find.byKey(const ValueKey('mode-current-opacity')),
                matching: find.byType(FractionalTranslation),
              )
              .first,
        )
        .translation
        .dy;
    await show(false, 100);
    await show(false, 200);
    expect(offset(), 0);
    expect(find.byKey(const ValueKey('summary-amount')), findsOneWidget);
    double width() =>
        tester.getSize(find.byKey(const ValueKey('summary-amount'))).width;
    await tester.pumpAndSettle();
    final startWidth = width();
    await show(false, 1234567);
    expect(width(), closeTo(startWidth, 0.01));
    var previousWidth = width();
    for (var i = 0; i < 5; i++) {
      await tester.pump(const Duration(milliseconds: 40));
      expect(width(), greaterThanOrEqualTo(previousWidth - 0.01));
      previousWidth = width();
    }
    await show(false, 100);
    previousWidth = width();
    for (var i = 0; i < 5; i++) {
      await tester.pump(const Duration(milliseconds: 40));
      expect(width(), lessThanOrEqualTo(previousWidth + 0.01));
      previousWidth = width();
    }
    await show(true, 200);
    expect(offset(), greaterThan(0));
    await tester.pump(const Duration(milliseconds: 90));
    expect(offset(), inExclusiveRange(0, 3));
    await tester.pumpAndSettle();
    await show(false, 200, reduced: true);
    expect(offset(), 0);
  });
}
