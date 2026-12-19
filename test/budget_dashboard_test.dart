import 'dart:async';

import 'package:drift/native.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:money_tracker/app/providers.dart';
import 'package:money_tracker/app/widgets/mode_summary.dart';
import 'package:money_tracker/features/ledger/data/database.dart';
import 'package:money_tracker/features/ledger/data/budget_repository.dart';
import 'package:money_tracker/features/ledger/data/ledger_repository.dart';
import 'package:money_tracker/features/ledger/data/preferences_repository.dart';
import 'package:money_tracker/features/ledger/domain/budget.dart';
import 'package:money_tracker/main.dart';

void main() {
  testWidgets('budget preview commits once and rolls into the next local day', (
    tester,
  ) async {
    final db = AppDatabase.forTesting(NativeDatabase.memory());
    addTearDown(() async {
      await tester.pumpWidget(const SizedBox.shrink());
      await tester.pump(Duration.zero);
      await tester.runAsync(
        () => db.close().timeout(const Duration(seconds: 5)),
      );
    });
    final now = DateTime.now();
    final day = budgetDay(now);
    await tester.runAsync(
      () => BudgetRepository(db)
          .save(
            BudgetPlan(
              id: 'test',
              amount: 100000,
              start: day,
              end: day + 9,
              rollover: BudgetRollover.spread,
            ),
            create: true,
          )
          .timeout(const Duration(seconds: 5)),
    );
    final clock = StreamController<DateTime>();
    addTearDown(() async {
      await tester.pumpWidget(const SizedBox.shrink());
      await tester.pump(Duration.zero);
      await clock.close();
    });
    tester.view.physicalSize = const Size(390, 850);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          databaseProvider.overrideWithValue(db),
          budgetClockProvider.overrideWith((ref) => clock.stream),
          preferencesProvider.overrideWith(
            (ref) => Stream.value(
              const AppPreferences(sound: false, haptics: false),
            ),
          ),
        ],
        child: const MoneyTrackerApp(showOnboarding: false),
      ),
    );
    clock.add(now);
    await tester.runAsync(() => BudgetRepository(db).watch().first);
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 1800));
    ModeSummary summary() =>
        tester.widget<ModeSummary>(find.byType(ModeSummary));
    expect(summary().labelOverride, 'Left today');
    expect(summary().amount, 10000);
    await tester.tap(find.byKey(const ValueKey('key-5')));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 1800));
    expect(summary().amount, 9500);
    await tester.tap(find.byKey(const ValueKey('keypad-save')));
    await tester.runAsync(
      () =>
          LedgerRepository(db)
              .watch()
              .firstWhere((s) => s.entries.isNotEmpty)
              .timeout(const Duration(seconds: 5)),
    );
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 1800));
    expect(summary().amount, 9500);
    expect(
      (await tester.runAsync(() => db.select(db.entries).get()))!.length,
      1,
    );
    final committed = (await tester.runAsync(
      () => db.select(db.entries).get(),
    ))!.single;
    await tester.runAsync(() => LedgerRepository(db).delete(committed.id));
    await tester.runAsync(
      () =>
          LedgerRepository(db)
              .watch()
              .firstWhere((s) => s.entries.isEmpty)
              .timeout(const Duration(seconds: 5)),
    );
    // Budget fill has a deliberate repeating wave: render finite transitions
    // without waiting for the entire scheduler to become idle.
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 1800));
    expect(summary().amount, 10000); // no keypad press after deletion
    await tester.runAsync(() => LedgerRepository(db).restore(committed.id));
    await tester.runAsync(
      () =>
          LedgerRepository(db)
              .watch()
              .firstWhere((s) => s.entries.isNotEmpty)
              .timeout(const Duration(seconds: 5)),
    );
    // Budget fill has a deliberate repeating wave: render finite transitions
    // without waiting for the entire scheduler to become idle.
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 1800));
    expect(summary().amount, 9500);
    await tester.tap(find.byKey(const ValueKey('open-finance')));
    // Budget fill has a deliberate repeating wave: render finite transitions
    // without waiting for the entire scheduler to become idle.
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 1800));
    expect(find.byKey(const ValueKey('budget-overview')), findsOneWidget);
    expect(find.byKey(const ValueKey('finance-sheet')), findsNothing);
    await tester.tap(find.byKey(const ValueKey('budget-back')));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 1800));
    expect(find.byKey(const ValueKey('finance-sheet')), findsOneWidget);
    await tester.binding.handlePopRoute();
    // Budget fill has a deliberate repeating wave: render finite transitions
    // without waiting for the entire scheduler to become idle.
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 1800));
    clock.add(budgetDate(day + 1));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 1800));
    expect(summary().amount, 11055);
    await tester.pumpWidget(const SizedBox.shrink());
  });
}
