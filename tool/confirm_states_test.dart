// Render isolated state frames: FLUTTER_ROOT=<sdk> flutter test tool/confirm_states_test.dart --update-goldens
import 'dart:io';

import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:money_tracker/app/theme.dart';
import 'package:money_tracker/app/widgets/confirm_key.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  setUpAll(() async {
    final root = Platform.environment['FLUTTER_ROOT']!;
    final icons = FontLoader('MaterialIcons')
      ..addFont(
        File(
          '$root/bin/cache/artifacts/material_fonts/MaterialIcons-Regular.otf',
        ).readAsBytes().then(ByteData.sublistView),
      );
    await icons.load();
  });
  for (final dark in [false, true]) {
    testWidgets('render confirm states ${dark ? 'dark' : 'light'}', (
      tester,
    ) async {
      final theme = buildTheme(dark: dark);
      final states = WidgetStatesController();
      final focus = FocusNode();
      addTearDown(states.dispose);
      addTearDown(focus.dispose);
      Widget frame({
        bool legacy = false,
        bool enabled = true,
        bool busy = false,
      }) {
        final save = enabled ? () {} : null;
        final child = legacy
            ? AnimatedContainer(
                duration: const Duration(milliseconds: 220),
                decoration: BoxDecoration(
                  color: theme.colorScheme.tertiaryContainer,
                  borderRadius: BorderRadius.circular(40),
                ),
                child: FilledButton(
                  key: const ValueKey('keypad-save'),
                  statesController: states,
                  style: FilledButton.styleFrom(
                    backgroundColor: theme.colorScheme.tertiaryContainer,
                    foregroundColor: theme.colorScheme.onTertiaryContainer,
                    padding: EdgeInsets.zero,
                    shape: const StadiumBorder(),
                  ),
                  onPressed: save,
                  child: const Icon(Icons.check_rounded, size: 32),
                ),
              )
            : ConfirmKey(
                label: 'Save expense',
                background: theme.colorScheme.tertiaryContainer,
                foreground: theme.colorScheme.onTertiaryContainer,
                saving: busy,
                onPressed: save,
                statesController: states,
                focusNode: focus,
              );
        return MaterialApp(
          theme: theme,
          home: Scaffold(
            body: Center(
              child: RepaintBoundary(
                key: const ValueKey('confirm-frame'),
                child: SizedBox(
                  width: 152,
                  height: 316,
                  child: ColoredBox(
                    color: theme.colorScheme.surface,
                    child: Center(
                      child: SizedBox(width: 88, height: 252, child: child),
                    ),
                  ),
                ),
              ),
            ),
          ),
        );
      }

      Future<void> capture(String name) => expectLater(
        find.byKey(const ValueKey('confirm-frame')),
        matchesGoldenFile(
          '../docs/confirm-states/${dark ? 'dark' : 'light'}-$name.png',
        ),
      );
      await tester.pumpWidget(frame(legacy: true));
      await tester.pumpAndSettle();
      final button = find.byKey(const ValueKey('keypad-save'));
      final material = find
          .descendant(of: button, matching: find.byType(Material))
          .first;
      debugPrint(
        'Legacy shape measurement: key=${tester.getSize(button)}, material=${tester.getSize(material)}',
      );
      await capture('legacy-enabled');
      var gesture = await tester.startGesture(tester.getCenter(button));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 100));
      await capture('legacy-pressed');
      await gesture.up();
      await tester.pumpAndSettle();
      expect(states.value.contains(WidgetState.pressed), isFalse);
      await tester.pumpWidget(frame(legacy: true, enabled: false));
      await tester.pumpAndSettle();
      await capture('legacy-disabled');
      await tester.pumpWidget(frame());
      await tester.pumpAndSettle();
      await capture('enabled');
      gesture = await tester.startGesture(tester.getCenter(button));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 100));
      await capture('pressed');
      await gesture.up();
      await tester.pumpAndSettle();
      await capture('released');
      focus.requestFocus();
      await tester.pumpAndSettle();
      await capture('focused');
      await tester.pumpWidget(frame(busy: true));
      await tester.pump(const Duration(milliseconds: 200));
      await capture('saving');
      await tester.pumpWidget(frame(enabled: false));
      await tester.pumpAndSettle();
      await capture('disabled');
      await tester.pumpWidget(frame());
      await tester.pumpAndSettle();
      await capture('ready-again');
      expect(tester.takeException(), isNull);
      await tester.pumpWidget(const SizedBox.shrink());
      await tester.pumpAndSettle();
    });
  }
}
