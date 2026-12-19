import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:money_tracker/app/widgets/vertical_mode_transition.dart';

void main() {
  testWidgets(
    'income rises, expense descends, and typing finishes a pending mode transition',
    (tester) async {
      Future<void> show(bool income, String amount) => tester.pumpWidget(
        MaterialApp(
          home: Center(
            child: VerticalModeTransition(
              income: income,
              revision: amount,
              child: Text(amount),
            ),
          ),
        ),
      );
      double y() => tester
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
      await show(false, '5');
      await show(true, '5');
      await tester.pump(const Duration(milliseconds: 80));
      expect(y(), greaterThan(0));
      await show(true, '56');
      expect(y(), 0);
      expect(find.text('5'), findsNothing);
      await show(false, '56');
      await tester.pump(const Duration(milliseconds: 80));
      expect(y(), lessThan(0));
      await tester.pumpAndSettle();
      expect(y(), 0);
    },
  );
}
