import 'sketch_helpers.dart';

import 'package:drift/native.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:money_tracker/app/providers.dart';
import 'package:money_tracker/features/ledger/data/database.dart';
import 'package:money_tracker/features/ledger/data/ledger_repository.dart';
import 'package:money_tracker/main.dart';
import 'package:money_tracker/features/ledger/data/preferences_repository.dart';

void main() {
  late AppDatabase db;
  late LedgerSnapshot snapshot;
  setUp(() async {
    db = AppDatabase.forTesting(NativeDatabase.memory());
    snapshot = await LedgerRepository(db).watch().first;
  });
  void cleanup(WidgetTester tester) {
    addTearDown(() async {
      await tester.pumpWidget(const SizedBox.shrink());
      await tester.pump(Duration.zero);
      await tester.runAsync(
        () => db.close().timeout(const Duration(seconds: 5)),
      );
    });
  }

  for (final width in [360.0, 1440.0]) {
    testWidgets(
      'empty app and search fit without a separate creation window at width $width',
      (tester) async {
        cleanup(tester);
        tester.view.physicalSize = Size(width, 1100);
        tester.view.devicePixelRatio = 1;
        addTearDown(tester.view.resetPhysicalSize);
        addTearDown(tester.view.resetDevicePixelRatio);
        await tester.pumpWidget(
          ProviderScope(
            overrides: [
              databaseProvider.overrideWithValue(db),
              preferencesProvider.overrideWith(
                (ref) => Stream.value(
                  const AppPreferences(sound: false, haptics: false),
                ),
              ),
              presetsProvider.overrideWith(
                (ref) => Stream.value([
                  const QuickExpensePreset(
                    id: 'parking',
                    name: 'Parking',
                    amount: 500,
                    walletId: 'cash',
                    categoryId: 'transport',
                  ),
                ]),
              ),
              ledgerProvider.overrideWith((ref) => Stream.value(snapshot)),
            ],
            child: const MoneyTrackerApp(showOnboarding: false),
          ),
        );
        await tester.pumpAndSettle();
        expect(
          tester.widget<Text>(find.byKey(const ValueKey('keypad-amount'))).data,
          '',
        );
        expect(tester.takeException(), isNull);
        if (width >= 900) {
          await tester.tap(find.text('Search').first);
        } else {
          await openSetup(tester);
          await Scrollable.ensureVisible(
            tester.element(find.text('Search transactions').last),
            alignment: .5,
          );
          await tester.pumpAndSettle();
          await tester.tap(find.text('Search transactions').last);
        }
        await tester.pumpAndSettle();
        expect(find.byTooltip('Add transaction'), findsNothing);
        expect(find.text('Save transaction'), findsNothing);
        expect(find.text('No transactions yet'), findsOneWidget);
        expect(tester.takeException(), isNull);
      },
    );
  }
  testWidgets(
    'the main keypad is the only creation flow and commits to SQLite',
    (tester) async {
      cleanup(tester);
      tester.view.physicalSize = const Size(390, 1100);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);
      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            databaseProvider.overrideWithValue(db),
            preferencesProvider.overrideWith(
              (ref) => Stream.value(
                const AppPreferences(sound: false, haptics: false),
              ),
            ),
            presetsProvider.overrideWith(
              (ref) => Stream.value([
                const QuickExpensePreset(
                  id: 'parking',
                  name: 'Parking',
                  amount: 500,
                  walletId: 'cash',
                  categoryId: 'transport',
                ),
              ]),
            ),
            ledgerProvider.overrideWith((ref) => Stream.value(snapshot)),
          ],
          child: const MoneyTrackerApp(showOnboarding: false),
        ),
      );
      await tester.pumpAndSettle();
      await openSetup(tester);
      await Scrollable.ensureVisible(
        tester.element(find.text('Search transactions').last),
        alignment: .5,
      );
      await tester.pumpAndSettle();
      await tester.tap(find.text('Search transactions').last);
      await tester.pumpAndSettle();
      expect(find.byTooltip('Add transaction'), findsNothing);
      await tester.tap(find.byTooltip('Back'));
      await tester.pumpAndSettle();
      await closeHistory(tester);
      for (final digit in ['1', '2', '5', '.', '5', '0']) {
        await tester.tap(find.byKey(ValueKey('key-$digit')));
        await tester.pump();
      }
      await tester.tap(find.byKey(const ValueKey('keypad-save')));
      final result = await tester.runAsync(
        () =>
            LedgerRepository(db)
                .watch()
                .firstWhere((s) => s.entries.isNotEmpty)
                .timeout(const Duration(seconds: 5)),
      );
      await tester.pumpAndSettle();
      expect(result!.entries.single.amount, 12550);
      expect(result.items.single.categoryId, isNull);
      expect(result.balance('cash'), -12550);
      expect(find.text('Save transaction'), findsNothing);
      expect(tester.takeException(), isNull);
    },
  );
}
