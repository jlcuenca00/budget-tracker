import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:money_tracker/app/widgets/entry_indicators.dart';

void main() {
  testWidgets(
    'indicators fade quickly without shifting layout and hidden controls cannot act',
    (tester) async {
      var taps = 0;
      Future<void> show(bool visible, {bool reduced = false}) =>
          tester.pumpWidget(
            MaterialApp(
              home: Scaffold(
                body: MediaQuery(
                  data: MediaQueryData(disableAnimations: reduced),
                  child: EntryIndicators(
                    visible: visible,
                    child: TextButton(
                      onPressed: () => taps++,
                      child: const Text('Wallet'),
                    ),
                  ),
                ),
              ),
            ),
          );
      double opacity() =>
          tester.widget<Opacity>(find.byType(Opacity).last).opacity;
      await show(false);
      expect(opacity(), 0);
      final bounds = tester.getSize(find.byType(EntryIndicators));
      await tester.tap(find.text('Wallet'), warnIfMissed: false);
      expect(taps, 0);
      await show(true);
      await tester.pump(const Duration(milliseconds: 60));
      expect(opacity(), greaterThan(0));
      expect(opacity(), lessThan(1));
      await tester.pump(const Duration(milliseconds: 60));
      expect(opacity(), 1);
      expect(tester.getSize(find.byType(EntryIndicators)), bounds);
      await tester.tap(find.text('Wallet'));
      expect(taps, 1);
      await show(false);
      await tester.pump(const Duration(milliseconds: 120));
      expect(opacity(), 0);
      await show(true, reduced: true);
      await tester.pump();
      expect(opacity(), 1);
    },
  );
}
