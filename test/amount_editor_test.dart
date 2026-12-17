import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:money_tracker/app/widgets/amount_editor.dart';
import 'package:money_tracker/app/widgets/entry_caret.dart';
import 'package:money_tracker/core/amount_input.dart';

void main() {
  testWidgets(
    'tap places caret for insertion without opening a system keyboard',
    (tester) async {
      final input = AmountInput();
      for (final digit in ['1', '2', '3']) {
        input.press(digit);
      }
      Future<void> show() => tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: Center(
              child: AmountEditor(
                input: input,
                empty: input.text == '0',
                income: false,
                active: true,
              ),
            ),
          ),
        ),
      );
      await show();
      final digits = find.byKey(const ValueKey('keypad-amount'));
      final currency = find.byKey(const ValueKey('amount-currency'));
      double baseline(Finder finder) {
        final text = tester.widget<Text>(finder);
        final painter = TextPainter(
          text: TextSpan(text: text.data, style: text.style),
          textDirection: TextDirection.ltr,
          textScaler: MediaQuery.textScalerOf(tester.element(finder)),
        )..layout();
        final ascent = painter.computeLineMetrics().first.baseline;
        painter.dispose();
        return tester.getRect(finder).top + ascent;
      }

      expect(baseline(currency), closeTo(baseline(digits), .5));
      final text = tester.widget<Text>(digits);
      final metrics = TextPainter(
        text: TextSpan(text: text.data, style: text.style),
        textDirection: TextDirection.ltr,
        textScaler: MediaQuery.textScalerOf(tester.element(digits)),
      )..layout();
      expect(
        tester
            .widget<EntryCaret>(find.byKey(const ValueKey('amount-caret')))
            .height,
        closeTo(metrics.preferredLineHeight, .01),
      );
      metrics.dispose();
      final rect = tester.getRect(digits);
      await tester.tapAt(Offset(rect.left + 1, rect.center.dy));
      await tester.pump();
      expect(input.cursor, 0);
      expect(tester.testTextInput.isVisible, isFalse);
      input.press('9');
      await show();
      expect(tester.widget<Text>(digits).data, '9123');
      expect(tester.widget<Text>(digits).style!.fontFamily, 'Manrope');
      expect(tester.widget<Text>(digits).style!.fontWeight, FontWeight.w700);
      expect(
        tester.widget<Text>(digits).style!.fontVariations!.single.value,
        750,
      );
      expect(
        tester
            .widget<Text>(find.byKey(const ValueKey('amount-currency')))
            .style!
            .fontSize,
        40,
      );
      expect(tester.widget<Text>(digits).style!.fontSize, 80);
      final last = tester.getRect(digits);
      await tester.tapAt(Offset(last.right - 1, last.center.dy));
      await tester.pump();
      expect(input.cursor, 4);
      input.press('backspace');
      await show();
      expect(tester.widget<Text>(digits).data, '912');
      input.clear();
      await show();
      expect(tester.widget<Text>(digits).data, '');
      expect(find.byKey(const ValueKey('amount-currency')), findsNothing);
      expect(find.byKey(const ValueKey('amount-caret')), findsOneWidget);
      await tester.pumpWidget(const SizedBox.shrink());
    },
  );
}
