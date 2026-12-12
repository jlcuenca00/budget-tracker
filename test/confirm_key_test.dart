import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:money_tracker/app/theme.dart';
import 'package:money_tracker/app/widgets/confirm_key.dart';

void main() {
  Widget frame({
    required WidgetStatesController states,
    required VoidCallback? save,
    bool busy = false,
    bool dark = false,
    bool reduced = false,
    FocusNode? focus,
    VoidCallback? released,
  }) {
    final theme = buildTheme(dark: dark);
    return MaterialApp(
      theme: theme,
      home: MediaQuery(
        data: MediaQueryData(disableAnimations: reduced),
        child: Scaffold(
          body: Center(
            child: SizedBox(
              width: 88,
              height: 252,
              child: ConfirmKey(
                label: 'Save expense',
                background: theme.colorScheme.tertiaryContainer,
                foreground: theme.colorScheme.onTertiaryContainer,
                saving: busy,
                statesController: states,
                focusNode: focus,
                onPressed: save,
                onReleaseComplete: released,
              ),
            ),
          ),
        ),
      ),
    );
  }

  testWidgets('release completion follows visible feedback, not submission', (
    tester,
  ) async {
    final states = WidgetStatesController();
    addTearDown(states.dispose);
    var saved = 0;
    var released = 0;
    await tester.pumpWidget(
      frame(states: states, save: () => saved++, released: () => released++),
    );
    await tester.pumpAndSettle();
    final gesture = await tester.startGesture(
      tester.getCenter(find.byKey(const ValueKey('keypad-save'))),
    );
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 160));
    expect(saved, 0);
    expect(released, 0);
    await gesture.up();
    expect(saved, 1);
    expect(released, 0);
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 160));
    expect(released, 1);
    final decoration =
        tester
                .widget<DecoratedBox>(
                  find.byKey(const ValueKey('soft-key-highlight')),
                )
                .decoration
            as BoxDecoration;
    expect((decoration.gradient! as RadialGradient).colors.first.a, 0);
    await tester.pumpAndSettle();
    expect(released, 1);
    final cancelled = await tester.startGesture(
      tester.getCenter(find.byKey(const ValueKey('keypad-save'))),
    );
    await tester.pump();
    await cancelled.cancel();
    await tester.pumpAndSettle();
    expect(saved, 1);
    expect(released, 1);
  });

  for (final dark in [false, true]) {
    testWidgets(
      'confirm ink/material share full key bounds and release/cancel clears press ($dark)',
      (tester) async {
        final states = WidgetStatesController();
        addTearDown(states.dispose);
        var calls = 0;
        await tester.pumpWidget(
          frame(states: states, dark: dark, save: () => calls++),
        );
        await tester.pumpAndSettle();
        final button = find.byKey(const ValueKey('keypad-save'));
        final material = find
            .descendant(of: button, matching: find.byType(Material))
            .first;
        final ink = find
            .descendant(of: button, matching: find.byType(InkWell))
            .first;
        expect(tester.getRect(material), tester.getRect(button));
        expect(tester.getRect(ink), tester.getRect(button));
        expect(
          tester.widget<Material>(material).shape,
          isA<RoundedRectangleBorder>(),
        );
        expect(
          tester.widget<InkWell>(ink).customBorder,
          tester.widget<Material>(material).shape,
        );
        final gesture = await tester.startGesture(tester.getCenter(button));
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 160));
        expect(states.value.contains(WidgetState.pressed), isTrue);
        final pressedShape =
            tester.widget<Material>(material).shape! as RoundedRectangleBorder;
        expect(
          pressedShape.borderRadius.resolve(TextDirection.ltr).topLeft.x,
          lessThan(30),
        );
        final glow =
            tester
                    .widget<DecoratedBox>(
                      find.byKey(const ValueKey('soft-key-highlight')),
                    )
                    .decoration
                as BoxDecoration;
        expect((glow.gradient! as RadialGradient).colors.last.a, 0);
        expect(
          (glow.gradient! as RadialGradient).colors.first.a,
          greaterThan(0),
        );
        await gesture.up();
        await tester.pumpAndSettle();
        expect(calls, 1);
        expect(states.value.contains(WidgetState.pressed), isFalse);
        final cancel = await tester.startGesture(tester.getCenter(button));
        await tester.pump();
        await cancel.cancel();
        await tester.pumpAndSettle();
        expect(calls, 1);
        expect(states.value.contains(WidgetState.pressed), isFalse);
        final drag = await tester.startGesture(tester.getCenter(button));
        await drag.moveBy(const Offset(150, 0));
        await tester.pump();
        await drag.up();
        await tester.pumpAndSettle();
        expect(calls, 1);
        expect(states.value.contains(WidgetState.pressed), isFalse);
        // Rounded paint must not eliminate the surrounding rectangular touch area.
        await tester.tapAt(tester.getTopLeft(button) + const Offset(2, 2));
        await tester.pumpAndSettle();
        expect(calls, 2);
        await tester.pumpWidget(const SizedBox.shrink());
      },
    );
  }

  testWidgets(
    'disabled and busy differ, next input re-enables, and keyboard focus remains visible',
    (tester) async {
      final states = WidgetStatesController();
      final focus = FocusNode();
      addTearDown(states.dispose);
      addTearDown(focus.dispose);
      var calls = 0;
      await tester.pumpWidget(frame(states: states, focus: focus, save: null));
      await tester.pumpAndSettle();
      final button = find.byType(FilledButton);
      final disabledColor = tester
          .widget<FilledButton>(button)
          .style!
          .backgroundColor!
          .resolve(states.value);
      expect(states.value.contains(WidgetState.disabled), isTrue);
      await tester.pumpWidget(
        frame(states: states, focus: focus, save: () => calls++, busy: true),
      );
      await tester.pump(const Duration(milliseconds: 200));
      expect(states.value.contains(WidgetState.disabled), isTrue);
      expect(states.value.contains(WidgetState.pressed), isFalse);
      expect(
        tester
            .widget<FilledButton>(button)
            .style!
            .backgroundColor!
            .resolve(states.value),
        isNot(disabledColor),
      );
      expect(find.byType(CircularProgressIndicator), findsOneWidget);
      await tester.tap(button);
      expect(calls, 0);
      await tester.pumpWidget(
        frame(states: states, focus: focus, save: () => calls++, reduced: true),
      );
      await tester.pumpAndSettle();
      expect(states.value.contains(WidgetState.disabled), isFalse);
      focus.requestFocus();
      await tester.pumpAndSettle();
      expect(states.value.contains(WidgetState.focused), isTrue);
      expect(states.value.contains(WidgetState.pressed), isFalse);
      expect(
        tester
            .widget<FilledButton>(button)
            .style!
            .side!
            .resolve(states.value)!
            .width,
        2,
      );
      await tester.sendKeyEvent(LogicalKeyboardKey.enter);
      await tester.pumpAndSettle();
      expect(calls, 1);
      expect(states.value.contains(WidgetState.pressed), isFalse);
      expect(find.byTooltip('Save expense'), findsOneWidget);
      await tester.pumpWidget(const SizedBox.shrink());
    },
  );
}
