import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:money_tracker/app/providers.dart';
import 'package:money_tracker/app/widgets/confirm_key.dart';
import 'package:money_tracker/features/ledger/data/database.dart';
import 'package:money_tracker/features/ledger/data/ledger_repository.dart';
import 'package:money_tracker/features/ledger/data/preferences_repository.dart';
import 'package:money_tracker/features/ledger/domain/ledger.dart';
import 'package:money_tracker/main.dart';

import 'sketch_helpers.dart';

void main() {
  testWidgets(
    'header type control is centered beside the pill and creates a valid transfer',
    (tester) async {
      tester.view.physicalSize = const Size(393, 850);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);
      final db = AppDatabase.forTesting(NativeDatabase.memory());
      addTearDown(db.close);
      final repository = LedgerRepository(db);
      final initial = await tester.runAsync(() async {
        await repository.watch().first;
        await repository.create(
          EntryDraft(
            kind: EntryKind.income,
            walletId: 'cash',
            amount: 100000,
            title: 'Income',
            occurredAt: DateTime.now(),
            items: const [SplitItem(name: 'Income', amount: 100000)],
          ),
        );
        return repository.watch().first;
      });
      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            databaseProvider.overrideWithValue(db),
            ledgerProvider.overrideWith((_) => Stream.value(initial!)),
            preferencesProvider.overrideWith(
              (_) => Stream.value(
                const AppPreferences(
                  walletId: 'cash',
                  sound: false,
                  haptics: false,
                ),
              ),
            ),
          ],
          child: const MoneyTrackerApp(),
        ),
      );
      await tester.pumpAndSettle();
      final button = tester.getRect(
        find.byKey(const ValueKey('keypad-edit-type')),
      );
      final pill = tester.getRect(find.byKey(const ValueKey('summary-pill')));
      expect(button.center.dy, closeTo(pill.center.dy, .1));
      expect(button.left, greaterThanOrEqualTo(pill.right + 7));
      await chooseType(tester, 'transfer');
      expect(find.text('Overall balance'), findsOneWidget);
      await tester.tap(find.byKey(const ValueKey('key-5')));
      await tester.pumpAndSettle();
      expect(
        tester.widget<ConfirmKey>(find.byType(ConfirmKey)).onPressed,
        isNull,
      );
      await tester.tap(find.byKey(const ValueKey('keypad-edit-type')));
      await tester.pumpAndSettle();
      final target = find.byKey(const ValueKey('to-maya'));
      await tester.ensureVisible(target);
      await tester.tap(target);
      await tester.tap(find.byKey(const ValueKey('close-entry-type')));
      await tester.pumpAndSettle();
      expect(
        tester.widget<ConfirmKey>(find.byType(ConfirmKey)).onPressed,
        isNotNull,
      );
      await tester.tap(find.byKey(const ValueKey('keypad-save')));
      final saved = await tester.runAsync(
        () => repository
            .watch()
            .firstWhere((s) => s.entries.any((e) => e.kind == 'transfer'))
            .timeout(const Duration(seconds: 5)),
      );
      final transfer = saved!.entries.singleWhere((e) => e.kind == 'transfer');
      expect(transfer.walletId, 'cash');
      expect(transfer.destinationId, 'maya');
      expect(transfer.amount, 500);
      expect(saved.items.where((i) => i.entryId == transfer.id), isEmpty);
      expect(saved.balance('cash'), 99500);
      expect(saved.balance('maya'), 500);
      expect(saved.balance('cash') + saved.balance('maya'), 100000);
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
    },
  );
}
