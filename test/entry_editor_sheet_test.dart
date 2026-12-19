import 'package:drift/native.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:money_tracker/app/providers.dart';
import 'package:money_tracker/features/ledger/data/database.dart';
import 'package:money_tracker/features/ledger/data/ledger_repository.dart';
import 'package:money_tracker/features/ledger/presentation/entry_editor.dart';

void main() {
  for (final dark in [false, true]) {
    testWidgets(
      'editor is a keyboard-safe sheet with fixed save and protected unsaved input (dark=$dark)',
      (tester) async {
        final db = AppDatabase.forTesting(NativeDatabase.memory());
        addTearDown(db.close);
        final snapshot = await tester.runAsync(() async {
          await db
              .into(db.wallets)
              .insert(WalletsCompanion.insert(id: 'maya', name: 'Maya'));
          return LedgerRepository(db).watch().first;
        });
        tester.view.physicalSize = const Size(360, 900);
        tester.view.devicePixelRatio = 1;
        addTearDown(tester.view.resetPhysicalSize);
        addTearDown(tester.view.resetDevicePixelRatio);
        addTearDown(tester.view.resetViewInsets);
        await tester.pumpWidget(
          ProviderScope(
            overrides: [databaseProvider.overrideWithValue(db)],
            child: MaterialApp(
              theme: ThemeData(
                brightness: dark ? Brightness.dark : Brightness.light,
              ),
              builder: (context, child) => MediaQuery(
                data: MediaQuery.of(context).copyWith(
                  textScaler: TextScaler.linear(1.4),
                  disableAnimations: true,
                ),
                child: child!,
              ),
              home: Scaffold(
                body: Builder(
                  builder: (context) => TextButton(
                    onPressed: () => showEntryEditor(context, snapshot!),
                    child: const Text('Open'),
                  ),
                ),
              ),
            ),
          ),
        );
        await tester.tap(find.text('Open'));
        await tester.pumpAndSettle();
        expect(find.byType(BottomSheet), findsOneWidget);
        expect(find.text('Itemize transaction'), findsNothing);
        await tester.enterText(
          find.byKey(const ValueKey('entry-title')),
          'Parking',
        );
        await tester.enterText(find.byKey(const ValueKey('entry-amount')), '5');
        tester.view.viewInsets = const FakeViewPadding(bottom: 300);
        await tester.pumpAndSettle();
        final save = find.byKey(const ValueKey('entry-save'));
        final before = tester.getRect(save);
        expect(before.bottom, lessThanOrEqualTo(600));
        await tester.drag(
          find.byKey(const ValueKey('entry-editor-fields')),
          const Offset(0, -180),
        );
        await tester.pumpAndSettle();
        expect(tester.getRect(save).top, closeTo(before.top, 0.01));
        await tester.ensureVisible(find.byKey(const ValueKey('entry-wallet')));
        await tester.tap(find.byKey(const ValueKey('entry-wallet')));
        await tester.pumpAndSettle();
        await tester.binding.handlePopRoute();
        await tester.pumpAndSettle();
        expect(find.text('Discard changes?'), findsNothing);
        expect(
          find.byKey(const ValueKey('entry-editor-sheet')),
          findsOneWidget,
        );
        await tester.tap(find.byKey(const ValueKey('entry-wallet')));
        await tester.pumpAndSettle();
        await tester.tap(find.byKey(const ValueKey('editor-option-maya')));
        await tester.pumpAndSettle();
        await tester.ensureVisible(
          find.byKey(const ValueKey('entry-category')),
        );
        await tester.tap(find.byKey(const ValueKey('entry-category')));
        await tester.pumpAndSettle();
        await tester.tap(find.byKey(const ValueKey('editor-option-food')));
        await tester.pumpAndSettle();
        expect(
          tester
              .widget<TextField>(find.byKey(const ValueKey('entry-amount')))
              .controller!
              .text,
          '5',
        );
        expect(
          await tester.runAsync(() => db.select(db.entries).get()),
          isEmpty,
        );
        await tester.tap(find.byTooltip('Close editor'));
        await tester.pumpAndSettle();
        expect(find.text('Discard changes?'), findsOneWidget);
        await tester.tap(find.text('Keep editing'));
        await tester.pumpAndSettle();
        expect(
          tester
              .widget<TextField>(find.byKey(const ValueKey('entry-title')))
              .controller!
              .text,
          'Parking',
        );
        await tester.tap(find.byTooltip('Close editor'));
        await tester.pumpAndSettle();
        await tester.tap(find.text('Discard'));
        await tester.pumpAndSettle();
        expect(find.byKey(const ValueKey('entry-editor-sheet')), findsNothing);
        expect(
          await tester.runAsync(() => db.select(db.entries).get()),
          isEmpty,
        );
        expect(tester.takeException(), isNull);
        await tester.pumpWidget(const SizedBox.shrink());
      },
    );
  }
}
