import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:money_tracker/app/widgets/pull_down_surface.dart';

void main() {
  testWidgets(
    'bottom handle follows drag in both directions and can interrupt a snap',
    (tester) async {
      tester.view.physicalSize = const Size(390, 800);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);
      final controller = AnimationController(
        vsync: tester,
        duration: const Duration(milliseconds: 220),
      );
      addTearDown(controller.dispose);
      var entryTaps = 0;
      const panel = Color(0xFFFFF0E8);
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: PullDownSurface(
              controller: controller,
              closedExtent: 350,
              topInset: 32,
              color: panel,
              expanded: false,
              enabled: true,
              onSettle: (open) => controller.animateTo(
                open ? 1 : 0,
                duration: const Duration(milliseconds: 140),
              ),
              entry: Center(
                child: TextButton(
                  onPressed: () => entryTaps++,
                  child: const Text('Entry'),
                ),
              ),
              history: const Text('Transactions'),
            ),
          ),
        ),
      );
      Rect surface() =>
          tester.getRect(find.byKey(const ValueKey('pull-surface')));
      final handle = find.byKey(const ValueKey('history-handle'));
      expect(surface().bottom, 350);
      final gesture = await tester.startGesture(tester.getCenter(handle));
      await gesture.moveBy(const Offset(0, 24));
      await tester.pump();
      final first = surface().bottom;
      await gesture.moveBy(const Offset(0, 80));
      await tester.pump();
      expect(surface().bottom, closeTo(first + 80, 0.1));
      await gesture.moveBy(const Offset(0, -35));
      await tester.pump();
      expect(surface().bottom, closeTo(first + 45, 0.1));
      await gesture.cancel();
      await tester.pumpAndSettle();
      expect(surface().bottom, 350);
      controller.forward();
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 90));
      final interruption = await tester.startGesture(tester.getCenter(handle));
      await interruption.moveBy(const Offset(0, -24));
      await tester.pump();
      final paused = surface().bottom;
      await tester.pump(const Duration(milliseconds: 100));
      expect(surface().bottom, paused);
      await interruption.moveBy(const Offset(0, -40));
      await tester.pump();
      expect(surface().bottom, closeTo(paused - 40, 0.1));
      await interruption.cancel();
      await tester.pumpAndSettle();
      controller.value = 1;
      await tester.pump();
      expect(surface().bottom, 795);
      expect(tester.getRect(handle).bottom, 795);
      expect(
        tester
            .widget<ClipRRect>(find.byKey(const ValueKey('pull-surface')))
            .borderRadius,
        const BorderRadius.vertical(bottom: Radius.circular(24)),
      );
      expect(
        tester
            .widget<ColoredBox>(find.byKey(const ValueKey('keypad-dimmer')))
            .color
            .a,
        closeTo(0.32, 0.01),
      );
      await tester.tap(find.text('Entry'), warnIfMissed: false);
      expect(entryTaps, 0);
      expect(find.byTooltip('Close transactions'), findsNothing);
      await tester.binding.handlePopRoute();
      await tester.pumpAndSettle();
      expect(surface().bottom, 350);
      await tester.pumpWidget(const SizedBox());
    },
  );
}
