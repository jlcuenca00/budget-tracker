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
  testWidgets('mode selection fills its button inside the shared amount panel', (
    tester,
  ) async {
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
    expect(pictures(active.debugLayer!), isNot(orderedEquals(activePictures)));
    await touch.cancel();
    await tester.pumpAndSettle();
    final idleKeyWidget = tester.widget(find.byKey(const ValueKey('key-8')));
    await tester.tap(find.byKey(const ValueKey('key-7')));
    await tester.pumpAndSettle();
    expect(find.text('−₱7'), findsOneWidget);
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
    final topTotal = tester.getRect(find.text('Spent today'));
    expect(topTotal.top, greaterThanOrEqualTo(24));
    final amount = tester.getRect(find.byKey(const ValueKey('keypad-amount')));
    expect(amount.center.dx, closeTo(panel.center.dx, 0.1));
    expect(find.text('money tracker'), findsNothing);
    expect(find.text('Category +'), findsNothing);

    final track = tester.getRect(find.byKey(const ValueKey('mode-track')));
    expect(panel.contains(track.topLeft), isTrue);
    expect(track.right, lessThanOrEqualTo(panel.right));
    expect(track.bottom, lessThanOrEqualTo(panel.bottom));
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
    final presetButton = find.byKey(const ValueKey('direct-parking'));
    final presetRect = tester.getRect(presetButton);
    expect(presetRect.width, closeTo(presetRect.height, 0.1));
    expect(presetRect.right, closeTo(panel.right, 0.1));
    expect(
      tester.widget<OutlinedButton>(presetButton).style!.shape!.resolve({}),
      isA<CircleBorder>(),
    );
    expect(
      find.byWidgetPredicate(
        (w) => w is Tooltip && w.message == 'Parking ₱5.00 · Cash',
      ),
      findsOneWidget,
    );
    final category = tester.getRect(
      find.byKey(const ValueKey('entry-category')),
    );
    expect(category.center.dx, greaterThan(amount.center.dx));
    final keys = [
      '7',
      '8',
      '9',
      '4',
      '5',
      '6',
      '1',
      '2',
      '3',
      '0',
      '.',
      'backspace',
    ];
    for (final key in keys) {
      final rect = tester.getRect(find.byKey(ValueKey('key-$key')));
      expect(rect.width, greaterThanOrEqualTo(48));
      expect(rect.height, greaterThanOrEqualTo(48));
    }
    final seven = tester.getRect(find.byKey(const ValueKey('key-7')));
    final eight = tester.getRect(find.byKey(const ValueKey('key-8')));
    final back = tester.getRect(find.byKey(const ValueKey('key-backspace')));
    final confirm = tester.getRect(find.byKey(const ValueKey('keypad-save')));
    expect(eight.left - seven.right, greaterThanOrEqualTo(8));
    expect(confirm.top - back.bottom, greaterThanOrEqualTo(8));
    final wallet = tester.getRect(
      find.byKey(const ValueKey('wallet-selector')),
    );
    expect(wallet.height, greaterThanOrEqualTo(48));
    expect(presetRect.left - wallet.right, greaterThanOrEqualTo(12));
    expect(find.byKey(const ValueKey('pay-gcash')), findsNothing);
    final activity = tester.getRect(find.byTooltip('Activity'));
    final entry = tester.getRect(find.byTooltip('Entry'));
    expect(entry.left - activity.right, greaterThanOrEqualTo(8));
    debugPrint(
      'Touch measurement 390: number=${seven.size}, confirm=${confirm.size}, keypad gap=${eight.left - seven.right}, save/backspace gap=${confirm.top - back.bottom}, wallet/preset gap=${presetRect.left - wallet.right}, dot gap=${entry.left - activity.right}',
    );
    expect(find.text('Save'), findsNothing);
    expect(find.byTooltip('Save income'), findsOneWidget);
    expect(find.byTooltip('Edit wallets'), findsNothing);
    expect(find.byTooltip('Quick presets'), findsNothing);
    expect(find.byTooltip('Mute sound effects'), findsNothing);
    expect(find.byTooltip('More'), findsOneWidget);
    await tester.drag(
      find.byKey(const ValueKey('direct-parking')),
      const Offset(-100, 0),
    );
    await tester.pumpAndSettle();
    expect(await tester.runAsync(() => db.select(db.entries).get()), isEmpty);
    for (final digit in ['1', '2', '3']) {
      await tester.tap(find.byKey(ValueKey('key-$digit')));
      await tester.pumpAndSettle();
    }
    await tester.tap(find.byKey(const ValueKey('key-backspace')));
    await tester.pumpAndSettle();
    expect(find.text('+₱12'), findsOneWidget);
    await tester.drag(find.byType(PageView), const Offset(330, 0));
    await tester.pumpAndSettle();
    expect(await tester.runAsync(() => db.select(db.entries).get()), isEmpty);
    await tester.tap(find.byTooltip('Entry'));
    await tester.pumpAndSettle();
    expect(find.text('+₱12'), findsOneWidget);
    await tester.longPress(find.byKey(const ValueKey('key-backspace')));
    await tester.pumpAndSettle();
    expect(find.text('+₱0'), findsOneWidget);
    await tester.tap(find.byTooltip('More'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Wallets').last);
    await tester.pumpAndSettle();
    await tester.tap(find.text('Edit wallet list'));
    await tester.pumpAndSettle();
    final rename = tester.getRect(find.byTooltip('Rename Cash'));
    final hide = tester.getRect(find.byTooltip('Hide Cash'));
    expect(rename.width, greaterThanOrEqualTo(48));
    expect(hide.width, greaterThanOrEqualTo(48));
    expect(hide.left - rename.right, greaterThanOrEqualTo(12));
    debugPrint(
      'Wallet management measurement: rename=${rename.size}, hide=${hide.size}, gap=${hide.left - rename.right}',
    );
    expect(tester.takeException(), isNull);
    await tester.pumpWidget(const SizedBox.shrink());
    await tester.pumpAndSettle();
  });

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
