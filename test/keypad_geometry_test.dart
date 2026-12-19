import 'sketch_helpers.dart';

import 'package:drift/native.dart';
import 'package:flutter/rendering.dart';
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
    'sketch geometry keeps summary, quick actions and keypad touch targets separated',
    (tester) async {
      final db = AppDatabase.forTesting(NativeDatabase.memory());
      addTearDown(() async {
        await tester.pumpWidget(const SizedBox.shrink());
        await tester.pump(Duration.zero);
        await tester.runAsync(
          () => db.close().timeout(const Duration(seconds: 5)),
        );
      });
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
          child: const MoneyTrackerApp(showOnboarding: false),
        ),
      );
      await tester.pumpAndSettle();
      // A held key's ink must not repaint its idle neighbor.
      final idle = tester.renderObject<RenderRepaintBoundary>(
        find.byKey(const ValueKey('paint-key-8')),
      );
      final active = tester.renderObject<RenderRepaintBoundary>(
        find.byKey(const ValueKey('paint-key-7')),
      );
      List<Object?> pictures(Layer layer) => [
        if (layer is PictureLayer) layer.picture,
        if (layer is ContainerLayer)
          for (
            var child = layer.firstChild;
            child != null;
            child = child.nextSibling
          )
            ...pictures(child),
      ];
      final idlePictures = pictures(idle.debugLayer!);
      final activePictures = pictures(active.debugLayer!);
      final touch = await tester.startGesture(
        tester.getCenter(find.byKey(const ValueKey('key-7'))),
      );
      await tester.pump();
      for (var frame = 0; frame < 8; frame++) {
        await tester.pump(const Duration(milliseconds: 16));
      }
      expect(idlePictures, isNotEmpty);
      expect(pictures(idle.debugLayer!), orderedEquals(idlePictures));
      expect(
        pictures(active.debugLayer!),
        isNot(orderedEquals(activePictures)),
      );
      await touch.cancel();
      await tester.pumpAndSettle();
      final idleKeyWidget = tester.widget(find.byKey(const ValueKey('key-8')));
      await tester.tap(find.byKey(const ValueKey('key-7')));
      await tester.pumpAndSettle();
      expect(
        tester.widget<Text>(find.byKey(const ValueKey('keypad-amount'))).data,
        '7',
      );
      expect(
        identical(
          tester.widget(find.byKey(const ValueKey('key-8'))),
          idleKeyWidget,
        ),
        isTrue,
      );
      await tester.longPress(find.byKey(const ValueKey('key-backspace')));
      await tester.pumpAndSettle();
      final panel = tester.getRect(find.byKey(const ValueKey('entry-panel')));
      final summary = tester.getRect(
        find.byKey(const ValueKey('summary-pill')),
      );
      expect(summary.top, greaterThanOrEqualTo(24));
      final summaryAmount = tester.getRect(
        find.byKey(const ValueKey('summary-amount')),
      );
      expect(summaryAmount.right, closeTo(summary.right - 18, 0.1));
      final amount = tester.getRect(
        find.byKey(const ValueKey('keypad-amount')),
      );
      expect(amount.center.dx, greaterThan(panel.center.dx));
      expect(amount.center.dy, closeTo(panel.center.dy, 0.5));
      final burstBounds = tester.getRect(
        find.byKey(const ValueKey('top-save-effect')),
      );
      expect(burstBounds.center.dx, closeTo(panel.center.dx, 0.5));
      expect(burstBounds.center.dy, closeTo(panel.center.dy, 0.5));
      expect(burstBounds, panel);
      expect(amount.right, lessThanOrEqualTo(panel.right - 24));
      final category = tester.getRect(
        find.byKey(const ValueKey('entry-category')),
      );
      final wallet = tester.getRect(
        find.byKey(const ValueKey('wallet-selector')),
      );
      expect(category.width, greaterThanOrEqualTo(48));
      expect(category.height, greaterThanOrEqualTo(48));
      expect(category.left - wallet.right, greaterThanOrEqualTo(8));
      final preset = find.byKey(const ValueKey('direct-parking'));
      final presetRect = tester.getRect(preset);
      expect(presetRect.left, closeTo(24, 0.1));
      final circle = tester.getRect(
        find.byKey(const ValueKey('preset-circle-parking')),
      );
      expect(circle.width, 72);
      expect(circle.width, circle.height);
      expect(presetRect.height, greaterThan(circle.height));
      final caption = find.descendant(
        of: preset,
        matching: find.text('Parking'),
      );
      expect(tester.getRect(caption).top, greaterThanOrEqualTo(circle.bottom));
      expect(
        tester
            .widget<DecoratedBox>(
              find.byKey(const ValueKey('preset-circle-parking')),
            )
            .decoration,
        isA<BoxDecoration>(),
      );
      for (final label in [
        '0',
        '1',
        '2',
        '3',
        '4',
        '5',
        '6',
        '7',
        '8',
        '9',
        '.',
        'backspace',
      ]) {
        final rect = tester.getRect(find.byKey(ValueKey('key-$label')));
        expect(rect.width, greaterThanOrEqualTo(48));
        expect(rect.height, greaterThanOrEqualTo(48));
      }
      final seven = tester.getRect(find.byKey(const ValueKey('key-7')));
      final eight = tester.getRect(find.byKey(const ValueKey('key-8')));
      final back = tester.getRect(find.byKey(const ValueKey('key-backspace')));
      final confirm = tester.getRect(find.byKey(const ValueKey('keypad-save')));
      expect(eight.left - seven.right, greaterThanOrEqualTo(8));
      expect(confirm.top - back.bottom, greaterThanOrEqualTo(8));
      expect(confirm.height, greaterThan(back.height * 2));
      debugPrint(
        'Sketch geometry: number=${seven.size}, confirm=${confirm.size}, preset=${presetRect.size}, summary top=${summary.top}',
      );
      expect(find.byTooltip('More'), findsNothing);
      await tester.drag(preset, const Offset(-100, 0));
      await tester.pumpAndSettle();
      expect(await tester.runAsync(() => db.select(db.entries).get()), isEmpty);
      await chooseType(tester, 'income');
      await tester.pumpAndSettle();
      expect(find.text('Overall balance'), findsOneWidget);
      expect(find.byTooltip('Save income'), findsOneWidget);
      await openSetup(tester);
      await Scrollable.ensureVisible(
        tester.element(find.text('Wallets').last),
        alignment: .5,
      );
      await tester.pumpAndSettle();
      await tester.tap(find.text('Wallets').last);
      await tester.pumpAndSettle();
      final rename = tester.getRect(find.byTooltip('Rename Cash'));
      final hide = tester.getRect(find.byTooltip('Hide Cash'));
      expect(rename.width, greaterThanOrEqualTo(48));
      expect(hide.width, greaterThanOrEqualTo(48));
      expect(hide.left - rename.right, greaterThanOrEqualTo(12));
      expect(tester.takeException(), isNull);
      await tester.pumpWidget(const SizedBox.shrink());
      await tester.pumpAndSettle();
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
      await tester.pumpAndSettle();
      expect(paints, findsNothing);
      await tester.pumpWidget(frame());
      expect(paints, findsNothing);
      expect(tester.takeException(), isNull);
    },
  );
}
