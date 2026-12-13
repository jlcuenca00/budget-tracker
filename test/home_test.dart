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
  tearDown(() => db.close());

  for (final width in [360.0, 1440.0]) {
    testWidgets('empty app and entry editor fit at width $width', (
      tester,
    ) async {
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
          child: const MoneyTrackerApp(),
        ),
      );
      await tester.pumpAndSettle();
      expect(find.text('₱0.00'), findsWidgets);
      expect(tester.takeException(), isNull);
      if (width >= 900) {
        await tester.tap(find.text('Activity').first);
      } else {
        await openSetup(tester);
        await tester.ensureVisible(find.text('Search transactions').last);
        await tester.tap(find.text('Search transactions').last);
      }
      await tester.pumpAndSettle();
      await tester.tap(find.byTooltip('Add transaction'));
      await tester.pumpAndSettle();
      expect(find.text('Save transaction'), findsOneWidget);
      expect(tester.takeException(), isNull);
      await tester.tap(find.text('Save transaction'));
      await tester.pumpAndSettle();
      expect(find.textContaining('Use a positive amount'), findsOneWidget);
      await tester.tap(find.text('Income').last);
      await tester.pumpAndSettle();
      await tester.tap(find.text('Transfer').last);
      await tester.pumpAndSettle();
      expect(find.byKey(const ValueKey('entry-destination')), findsOneWidget);
      expect(tester.takeException(), isNull);
    });
  }
  testWidgets('a transaction entered through the form commits to SQLite', (
    tester,
  ) async {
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
        child: const MoneyTrackerApp(),
      ),
    );
    await tester.pumpAndSettle();
    await openSetup(tester);
    await tester.ensureVisible(find.text('Search transactions').last);
    await tester.tap(find.text('Search transactions').last);
    await tester.pumpAndSettle();
    await tester.tap(find.byTooltip('Add transaction'));
    await tester.pumpAndSettle();
    await tester.enterText(find.byKey(const ValueKey('entry-title')), 'Lunch');
    await tester.enterText(
      find.byKey(const ValueKey('entry-amount')),
      '125.50',
    );
    await tester.tap(find.text('Save transaction'));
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
  });
}
