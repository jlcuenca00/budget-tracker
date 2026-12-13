import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:money_tracker/app/widgets/scroll_edge_shadows.dart';

void main() {
  for (final reduced in [false, true]) {
    testWidgets(
      'reversed scroll shadows track hidden content and disappear when all rows fit (reduced=$reduced)',
      (tester) async {
        final controller = ScrollController();
        addTearDown(controller.dispose);
        Widget screen(int count) => MaterialApp(
          builder: (context, child) => MediaQuery(
            data: MediaQuery.of(context).copyWith(disableAnimations: reduced),
            child: child!,
          ),
          home: Scaffold(
            body: SizedBox(
              height: 300,
              child: ScrollEdgeShadows(
                controller: controller,
                child: ListView.builder(
                  controller: controller,
                  reverse: true,
                  itemCount: count,
                  padding: EdgeInsets.zero,
                  itemBuilder: (_, index) =>
                      SizedBox(height: 56, child: Text('$index')),
                ),
              ),
            ),
          ),
        );
        double alpha(String side) {
          final finder = find.byKey(ValueKey('recent-shadow-$side'));
          expect(tester.getSize(finder).height, 6);
          final decoration =
              tester.widget<DecoratedBox>(finder).decoration as BoxDecoration;
          return (decoration.gradient! as LinearGradient).colors.first.a;
        }

        await tester.pumpWidget(screen(30));
        await tester.pumpAndSettle();
        expect(alpha('top'), greaterThan(0));
        expect(alpha('bottom'), 0);
        controller.jumpTo(controller.position.maxScrollExtent);
        await tester.pumpAndSettle();
        expect(alpha('top'), 0);
        expect(alpha('bottom'), greaterThan(0));
        controller.jumpTo(controller.position.maxScrollExtent / 2);
        await tester.pumpAndSettle();
        expect(alpha('top'), greaterThan(0));
        expect(alpha('bottom'), greaterThan(0));
        await tester.drag(find.byType(ListView), const Offset(0, -80));
        await tester.pumpAndSettle();
        expect(
          controller.offset,
          isNot(controller.position.maxScrollExtent / 2),
        );
        await tester.pumpWidget(screen(2));
        await tester.pumpAndSettle();
        expect(alpha('top'), 0);
        expect(alpha('bottom'), 0);
        expect(find.byKey(const ValueKey('recent-fade-top')), findsNothing);
        expect(find.byKey(const ValueKey('recent-fade-bottom')), findsNothing);
        expect(tester.takeException(), isNull);
        await tester.pumpWidget(const SizedBox.shrink());
      },
    );
  }
}
