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
      // A touch that never becomes a drag must not stop the running snap.
      final nearTap = await tester.startGesture(tester.getCenter(handle));
      await nearTap.up();
      await tester.pump(const Duration(milliseconds: 20));
      expect(controller.isAnimating, isTrue);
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
      expect(surface().bottom, 740);
      expect(tester.getRect(handle).bottom, 752);
      expect(tester.getRect(handle).height, 60);
      expect(
        tester
            .widget<ClipRRect>(find.byKey(const ValueKey('pull-surface')))
            .borderRadius,
        const BorderRadius.vertical(bottom: Radius.circular(36)),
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
      await tester.drag(find.text('Transactions'), const Offset(0, -90));
      await tester.pumpAndSettle();
      expect(surface().bottom, 350);
      controller.value = 1;
      await tester.pump();
      await tester.binding.handlePopRoute();
      await tester.pumpAndSettle();
      expect(surface().bottom, 350);
      await tester.pumpWidget(const SizedBox());
    },
  );
  testWidgets(
    'older entries scroll normally; only upward drag at newest end dismisses',
    (tester) async {
      tester.view.physicalSize = const Size(390, 800);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);
      final panel = AnimationController(
        vsync: tester,
        duration: const Duration(milliseconds: 140),
        value: 1,
      );
      final scroll = ScrollController();
      addTearDown(panel.dispose);
      addTearDown(scroll.dispose);
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: PullDownSurface(
              controller: panel,
              closedExtent: 350,
              topInset: 32,
              color: Colors.orange.shade50,
              entry: const Text('Entry'),
              expanded: true,
              enabled: true,
              onSettle: (open) => panel.animateTo(
                open ? 1 : 0,
                duration: const Duration(milliseconds: 140),
              ),
              history: ListView.builder(
                key: const ValueKey('test-history'),
                controller: scroll,
                reverse: true,
                physics: const AlwaysScrollableScrollPhysics(
                  parent: ClampingScrollPhysics(),
                ),
                itemCount: 40,
                itemBuilder: (_, i) =>
                    SizedBox(height: 48, child: Text('Entry $i')),
              ),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();
      expect(scroll.offset, 0);
      expect(
        tester.getRect(find.text('Entry 0')).top,
        greaterThan(tester.getRect(find.text('Entry 1')).top),
      );
      await tester.drag(
        find.byKey(const ValueKey('test-history')),
        const Offset(0, 220),
      );
      await tester.pumpAndSettle();
      expect(scroll.offset, greaterThan(0));
      expect(panel.value, 1);
      await tester.drag(
        find.byKey(const ValueKey('test-history')),
        const Offset(0, -50),
      );
      await tester.pumpAndSettle();
      expect(panel.value, 1);
      scroll.jumpTo(0);
      await tester.pumpAndSettle();
      await tester.drag(
        find.byKey(const ValueKey('test-history')),
        const Offset(0, -120),
      );
      await tester.pumpAndSettle();
      expect(panel.value, 0);
      await tester.pumpWidget(const SizedBox());
    },
  );
}
