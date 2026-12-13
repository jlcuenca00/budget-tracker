import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter/services.dart';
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
  for (final darkPanel in [false, true]) {
    testWidgets(
      'top panel paints the status inset with its own contrast (dark=$darkPanel)',
      (tester) async {
        tester.view.physicalSize = const Size(390, 850);
        tester.view.devicePixelRatio = 1;
        tester.view.padding = const FakeViewPadding(top: 32);
        tester.view.viewPadding = const FakeViewPadding(top: 32);
        addTearDown(tester.view.resetPhysicalSize);
        addTearDown(tester.view.resetDevicePixelRatio);
        addTearDown(tester.view.resetPadding);
        addTearDown(tester.view.resetViewPadding);
        final color = darkPanel
            ? const Color(0xFF25352C)
            : const Color(0xFFF2DFCA);
        final baseline = SystemUiOverlayStyle(
          statusBarIconBrightness: darkPanel
              ? Brightness.dark
              : Brightness.light,
        );
        await tester.pumpWidget(
          MaterialApp(
            theme: ThemeData(
              brightness: darkPanel ? Brightness.light : Brightness.dark,
            ),
            home: AnnotatedRegion<SystemUiOverlayStyle>(
              key: const ValueKey('baseline-bars'),
              value: baseline,
              child: Scaffold(
                body: Builder(
                  builder: (context) => Center(
                    child: TextButton(
                      onPressed: () => showTopPanel(
                        context,
                        name: 'settings',
                        color: color,
                        builder: (_, controller) => ListView(
                          controller: controller,
                          padding: EdgeInsets.zero,
                          children: const [
                            Text('Safe content', key: ValueKey('safe-content')),
                          ],
                        ),
                      ),
                      child: const Text('Open'),
                    ),
                  ),
                ),
              ),
            ),
          ),
        );
        await tester.tap(find.text('Open'));
        await tester.pumpAndSettle();
        final panel = find.byKey(const ValueKey('top-panel'));
        expect(tester.getRect(panel).top, 0);
        expect(tester.widget<Material>(panel).color, color);
        expect(
          tester.getRect(find.byKey(const ValueKey('safe-content'))).top,
          greaterThanOrEqualTo(32),
        );
        final region = tester.widget<AnnotatedRegion<SystemUiOverlayStyle>>(
          find.byKey(const ValueKey('top-panel-system-bars')),
        );
        expect(region.value.statusBarColor, Colors.transparent);
        expect(
          region.value.statusBarIconBrightness,
          darkPanel ? Brightness.light : Brightness.dark,
        );
        expect(region.value.systemNavigationBarColor, isNull);
        expect(region.value.systemNavigationBarIconBrightness, isNull);
        await tester.binding.handlePopRoute();
        await tester.pumpAndSettle();
        expect(
          find.byKey(const ValueKey('top-panel-system-bars')),
          findsNothing,
        );
        expect(
          tester
              .widget<AnnotatedRegion<SystemUiOverlayStyle>>(
                find.byKey(const ValueKey('baseline-bars')),
              )
              .value,
          baseline,
        );
        expect(tester.takeException(), isNull);
      },
    );
  }
}
