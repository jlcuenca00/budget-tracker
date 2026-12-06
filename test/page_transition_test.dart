import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:money_tracker/app/widgets/page_transition.dart';

void main() {
  testWidgets('navigation animates once and ledger rebuilds do not replay it', (
    tester,
  ) async {
    Widget screen(int page, String label, {bool reduced = false}) =>
        MaterialApp(
          home: MediaQuery(
            data: MediaQueryData(disableAnimations: reduced),
            child: PageTransition(page: page, child: Text(label)),
          ),
        );
    await tester.pumpWidget(screen(0, 'Home'));
    await tester.pumpWidget(screen(1, 'Activity'));
    final fade = tester.widget<FadeTransition>(
      find.descendant(
        of: find.byType(PageTransition),
        matching: find.byType(FadeTransition),
      ),
    );
    expect(fade.opacity.value, 0);
    await tester.pumpAndSettle();
    expect(fade.opacity.value, 1);
    await tester.pumpWidget(screen(1, 'Updated ledger'));
    expect(fade.opacity.value, 1);
    expect(find.text('Updated ledger'), findsOneWidget);
    await tester.pumpWidget(screen(3, 'Insights', reduced: true));
    expect(
      find.descendant(
        of: find.byType(PageTransition),
        matching: find.byType(FadeTransition),
      ),
      findsNothing,
    );
    expect(find.text('Insights'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });
}
