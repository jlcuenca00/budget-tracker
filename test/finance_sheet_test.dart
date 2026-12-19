import 'package:drift/native.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:money_tracker/app/providers.dart';
import 'package:money_tracker/app/widgets/amount_editor.dart';
import 'package:money_tracker/features/ledger/data/database.dart';
import 'package:money_tracker/features/ledger/data/ledger_repository.dart';
import 'package:money_tracker/features/ledger/data/preferences_repository.dart';
import 'package:money_tracker/main.dart';

void main() {
  testWidgets(
    'pill opens a partial bottom sheet and dismissals retain the draft caret',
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
        () =>
            LedgerRepository(db)
                .watch()
                .first
                .timeout(const Duration(seconds: 5)),
      );
      tester.view.physicalSize = const Size(390, 850);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);
      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            databaseProvider.overrideWithValue(db),
            ledgerProvider.overrideWith((ref) => Stream.value(data!)),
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
      for (final digit in ['1', '2', '3']) {
        await tester.tap(find.byKey(ValueKey('key-$digit')));
      }
      await tester.pumpAndSettle();
      final digits = find.byKey(const ValueKey('keypad-amount'));
      final rect = tester.getRect(digits);
      await tester.tapAt(Offset(rect.left + 1, rect.center.dy));
      await tester.pump();
      expect(
        tester.widget<AmountEditor>(find.byType(AmountEditor)).input.cursor,
        0,
      );
      Future<void> open() async {
        await tester.tap(find.byKey(const ValueKey('open-finance')));
        await tester.pumpAndSettle();
        expect(find.byKey(const ValueKey('finance-sheet')), findsOneWidget);
        expect(
          tester.getRect(find.byKey(const ValueKey('finance-sheet'))).top,
          greaterThan(100),
        );
      }

      await open();
      await tester.tapAt(const Offset(8, 80));
      await tester.pumpAndSettle();
      expect(find.byKey(const ValueKey('finance-sheet')), findsNothing);
      expect(tester.widget<Text>(digits).data, '123');
      expect(
        tester.widget<AmountEditor>(find.byType(AmountEditor)).input.cursor,
        0,
      );
      await open();
      await tester.drag(
        find.byKey(const ValueKey('finance-sheet')),
        const Offset(0, 650),
      );
      await tester.pumpAndSettle();
      expect(find.byKey(const ValueKey('finance-sheet')), findsNothing);
      await open();
      await tester.binding.handlePopRoute();
      await tester.pumpAndSettle();
      expect(find.byKey(const ValueKey('finance-sheet')), findsNothing);
      await open();
      final insightTile = tester.widget<ListTile>(
        find
            .ancestor(
              of: find.text('Insights').last,
              matching: find.byType(ListTile),
            )
            .first,
      );
      expect(insightTile.trailing, isNull);
      await tester.tap(find.text('Insights').last);
      await tester.pumpAndSettle();
      expect(find.byKey(const ValueKey('insights-sheet')), findsOneWidget);
      expect(find.byTooltip('Add transaction'), findsNothing);
      await tester.binding.handlePopRoute();
      await tester.pumpAndSettle();
      expect(find.byKey(const ValueKey('finance-sheet')), findsOneWidget);
      await tester.binding.handlePopRoute();
      await tester.pumpAndSettle();
      expect(tester.widget<Text>(digits).data, '123');
      expect(
        tester.widget<AmountEditor>(find.byType(AmountEditor)).input.cursor,
        0,
      );
      await tester.pumpWidget(const SizedBox.shrink());
      await tester.pump(Duration.zero);
    },
    timeout: const Timeout(Duration(seconds: 45)),
  );
}
