import 'package:drift/native.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:money_tracker/app/providers.dart';
import 'package:money_tracker/app/widgets/pixel_burst.dart';
import 'package:money_tracker/features/ledger/data/database.dart';
import 'package:money_tracker/features/ledger/data/ledger_repository.dart';
import 'package:money_tracker/features/ledger/data/preferences_repository.dart';
import 'package:money_tracker/main.dart';

void main() {
  testWidgets(
    'mode selection fills its button inside the shared amount panel',
    (tester) async {
      final db = AppDatabase.forTesting(NativeDatabase.memory());
      addTearDown(db.close);
      final data = await tester.runAsync(
        () => LedgerRepository(db).watch().first,
      );
      tester.view.physicalSize = const Size(390, 900);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);
      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            databaseProvider.overrideWithValue(db),
            ledgerProvider.overrideWith((ref) => Stream.value(data!)),
            presetsProvider.overrideWith(
              (ref) => Stream.value(const [
                QuickExpensePreset(
                  id: 'parking',
                  name: 'Parking',
                  amount: 500,
                  walletId: 'cash',
                  categoryId: 'transport',
                ),
              ]),
            ),
            preferencesProvider.overrideWith(
              (ref) => Stream.value(
                const AppPreferences(sound: false, haptics: false),
              ),
            ),
          ],
          child: const MoneyTrackerApp(),
        ),
      );
      await tester.pumpAndSettle();
      final panel = tester.getRect(find.byKey(const ValueKey('entry-panel')));
      final track = tester.getRect(find.byKey(const ValueKey('mode-track')));
      expect(panel.contains(track.topLeft), isTrue);
      expect(panel.contains(track.bottomRight), isTrue);
      for (final mode in ['expense', 'income']) {
        await tester.tap(find.byKey(ValueKey('mode-$mode')));
        await tester.pumpAndSettle();
        final button = tester.getRect(find.byKey(ValueKey('mode-$mode')));
        final selection = tester.getRect(
          find.byKey(const ValueKey('mode-selection')),
        );
        expect(selection.left, closeTo(button.left, 0.1));
        expect(selection.top, closeTo(button.top, 0.1));
        expect(selection.width, closeTo(button.width, 0.1));
        expect(selection.height, closeTo(button.height, 0.1));
      }
      expect(
        find.widgetWithText(OutlinedButton, 'Parking ₱5.00 · Cash'),
        findsOneWidget,
      );
      expect(find.text('Save'), findsNothing);
      expect(find.byTooltip('Save income'), findsOneWidget);
      expect(find.byTooltip('Edit wallets'), findsNothing);
      expect(find.byTooltip('Quick presets'), findsNothing);
      expect(find.byTooltip('Mute sound effects'), findsNothing);
      expect(find.byTooltip('More'), findsOneWidget);
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets(
    'completed feedback releases its paint subtree and does not restart on typing rebuilds',
    (tester) async {
      Widget frame() => MaterialApp(
        home: SizedBox(
          width: 320,
          height: 220,
          child: PixelBurst(
            key: ValueKey('save'),
            label: '−₱5.00',
            income: false,
            reducedMotion: false,
          ),
        ),
      );
      await tester.pumpWidget(frame());
      final paints = find.descendant(
        of: find.byType(PixelBurst),
        matching: find.byType(CustomPaint),
      );
      expect(paints, findsOneWidget);
      await tester.pump(const Duration(seconds: 1));
      await tester.pump();
      expect(paints, findsNothing);
      await tester.pumpWidget(frame());
      expect(paints, findsNothing);
      expect(tester.takeException(), isNull);
    },
  );
}
