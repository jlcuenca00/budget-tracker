import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:money_tracker/app/widgets/rolling_amount.dart';

void main() {
  testWidgets(
    'moving digits fade without blur and reduced motion settles immediately',
    (tester) async {
      Future<void> show(int amount, {bool reduced = false}) =>
          tester.pumpWidget(
            MaterialApp(
              home: MediaQuery(
                data: MediaQueryData(disableAnimations: reduced),
                child: Scaffold(
                  body: Center(child: RollingAmount(amount: amount)),
                ),
              ),
            ),
          );
      await show(100);
      expect(find.byType(ImageFiltered), findsNothing);
      await show(200);
      await tester.pump(const Duration(milliseconds: 90));
      expect(find.byType(ImageFiltered), findsNothing);
      final rollingInk = tester
          .widgetList<Text>(find.byType(Text))
          .map((text) => text.style?.color?.a)
          .whereType<double>();
      expect(rollingInk.any((alpha) => alpha > 0 && alpha < 1), isTrue);
      await tester.pumpAndSettle();
      expect(find.byType(ImageFiltered), findsNothing);
      await show(300, reduced: true);
      expect(find.byType(ImageFiltered), findsNothing);
    },
  );
}
