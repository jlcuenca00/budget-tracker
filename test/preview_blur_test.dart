import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:money_tracker/app/widgets/rolling_amount.dart';

void main() {
  testWidgets(
    'moving digits slide/fade with optional blur; reduced motion skips effects',
    (tester) async {
      Future<void> show(int amount, {bool reduced = false, bool blur = true}) =>
          tester.pumpWidget(
            MaterialApp(
              home: MediaQuery(
                data: MediaQueryData(disableAnimations: reduced),
                child: Scaffold(
                  body: Center(
                    child: RollingAmount(amount: amount, enableBlur: blur),
                  ),
                ),
              ),
            ),
          );
      await show(100);
      expect(find.byType(ImageFiltered), findsNothing);
      await show(200);
      await tester.pump(const Duration(milliseconds: 90));
      expect(find.byType(ImageFiltered), findsWidgets);
      final rollingInk = tester
          .widgetList<Text>(find.byType(Text))
          .map((text) => text.style?.color?.a)
          .whereType<double>();
      expect(rollingInk.any((alpha) => alpha > 0 && alpha < 1), isTrue);
      await tester.pump(const Duration(milliseconds: 120));
      // At 210ms this is still rolling; the former 200ms animation was done.
      expect(find.byType(ImageFiltered), findsWidgets);
      await tester.pump(const Duration(milliseconds: 60));
      expect(find.byType(ImageFiltered), findsNothing);
      await show(300, blur: false);
      await tester.pump(const Duration(milliseconds: 90));
      expect(find.byType(ImageFiltered), findsNothing);
      await tester.pumpAndSettle();
      await show(400, reduced: true);
      expect(find.byType(ImageFiltered), findsNothing);
    },
  );
}
