import 'sketch_helpers.dart';

import 'package:drift/native.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:money_tracker/app/providers.dart';
import 'package:money_tracker/features/ledger/data/database.dart';
import 'package:money_tracker/features/ledger/data/ledger_repository.dart';
import 'package:money_tracker/features/ledger/data/preferences_repository.dart';
import 'package:money_tracker/main.dart';
import 'package:money_tracker/app/theme.dart';

void main() {
  test('both themes retain ripple feedback without shader sparkle', () {
    for (final dark in [false, true]) {
      expect(buildTheme(dark: dark).splashFactory, InkRipple.splashFactory);
    }
  });
  testWidgets(
    'System follows phone brightness and Appearance/Feedback controls persist overrides',
    (tester) async {
      final db = AppDatabase.forTesting(NativeDatabase.memory());
      addTearDown(() async {
        await tester.pumpWidget(const SizedBox.shrink());
        await tester.pump(Duration.zero);
        await tester.runAsync(
          () => db.close().timeout(const Duration(seconds: 5)),
        );
      });
      final snapshot = await tester.runAsync(
        () => LedgerRepository(db).watch().first,
      );
      tester.view.physicalSize = const Size(390, 900);
      tester.view.devicePixelRatio = 1;
      tester.platformDispatcher.platformBrightnessTestValue = Brightness.dark;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);
      addTearDown(tester.platformDispatcher.clearPlatformBrightnessTestValue);
      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            databaseProvider.overrideWithValue(db),
            ledgerProvider.overrideWith((ref) => Stream.value(snapshot!)),
          ],
          child: const MoneyTrackerApp(showOnboarding: false),
        ),
      );
      await tester.runAsync(() => db.select(db.appSettings).get());
      await tester.pumpAndSettle();
      expect(
        Theme.of(tester.element(find.byKey(const ValueKey('keypad-amount'))))
            .brightness,
        Brightness.dark,
      );
      await openSetup(tester);
      await tester.tap(find.byKey(const ValueKey('theme-light')));
      await tester.pumpAndSettle();
      final light = await tester.runAsync(
        () =>
            PreferencesRepository(db)
                .watch()
                .firstWhere((p) => p.theme == PreferredTheme.light)
                .timeout(const Duration(seconds: 5)),
      );
      await tester.pumpAndSettle();
      expect(light!.theme, PreferredTheme.light);
      expect(
        Theme.of(tester.element(find.text('Appearance'))).brightness,
        Brightness.light,
      );
      await Scrollable.ensureVisible(
        tester.element(find.widgetWithText(SwitchListTile, 'Sound effects')),
        alignment: .5,
      );
      await tester.pumpAndSettle();
      await tester.tap(find.widgetWithText(SwitchListTile, 'Sound effects'));
      await tester.runAsync(
        () =>
            PreferencesRepository(db)
                .watch()
                .firstWhere((p) => !p.sound)
                .timeout(const Duration(seconds: 5)),
      );
      await tester.pumpAndSettle();
      await Scrollable.ensureVisible(
        tester.element(find.widgetWithText(SwitchListTile, 'Vibration')),
        alignment: .5,
      );
      await tester.pumpAndSettle();
      await tester.tap(find.widgetWithText(SwitchListTile, 'Vibration'));
      final muted = await tester.runAsync(
        () =>
            PreferencesRepository(db)
                .watch()
                .firstWhere((p) => !p.haptics)
                .timeout(const Duration(seconds: 5)),
      );
      await tester.pumpAndSettle();
      expect(muted!.sound, isFalse);
      expect(muted.haptics, isFalse);
      expect(tester.takeException(), isNull);
      await tester.pumpWidget(const SizedBox.shrink());
      await tester.pumpAndSettle();
    },
  );
}
