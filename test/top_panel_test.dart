import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:money_tracker/app/widgets/top_panel.dart';

void main() {
  testWidgets(
    'top panel enters from above, cancels short drags and closes upward',
    (tester) async {
      tester.view.physicalSize = const Size(390, 850);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: Builder(
              builder: (context) => TextButton(
                onPressed: () => showTopPanel(
                  context,
                  name: 'settings',
                  builder: (_, controller) => ListView(
                    controller: controller,
                    children: const [Text('Settings content')],
                  ),
                ),
                child: const Text('Open'),
              ),
            ),
          ),
        ),
      );
      Future<void> open() async {
        await tester.tap(find.text('Open'));
        await tester.pumpAndSettle();
        final rect = tester.getRect(find.byKey(const ValueKey('top-panel')));
        expect(rect.top, 0);
        expect(rect.bottom, lessThan(850));
      }

      await tester.tap(find.text('Open'));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 60));
      expect(
        tester.getRect(find.byKey(const ValueKey('top-panel'))).top,
        lessThan(0),
      );
      await tester.pumpAndSettle();
      final handle = find.byKey(const ValueKey('top-panel-handle'));
      final gesture = await tester.startGesture(tester.getCenter(handle));
      await gesture.moveBy(const Offset(0, -30));
      await gesture.cancel();
      await tester.pumpAndSettle();
      expect(find.text('Settings content'), findsOneWidget);
      await tester.drag(handle, const Offset(0, -250));
      await tester.pumpAndSettle();
      expect(find.text('Settings content'), findsNothing);
      await open();
      await tester.tapAt(const Offset(10, 820));
      await tester.pumpAndSettle();
      expect(find.text('Settings content'), findsNothing);
      await open();
      await tester.binding.handlePopRoute();
      await tester.pumpAndSettle();
      expect(find.text('Settings content'), findsNothing);
      expect(tester.takeException(), isNull);
    },
  );
}
