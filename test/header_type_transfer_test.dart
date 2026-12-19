import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:money_tracker/app/providers.dart';
import 'package:money_tracker/app/widgets/confirm_key.dart';
import 'package:money_tracker/app/widgets/amount_editor.dart';
import 'package:money_tracker/features/ledger/data/database.dart';
import 'package:money_tracker/features/ledger/data/ledger_repository.dart';
import 'package:money_tracker/features/ledger/data/preferences_repository.dart';
import 'package:money_tracker/features/ledger/domain/ledger.dart';
import 'package:money_tracker/main.dart';

import 'sketch_helpers.dart';

import 'package:money_tracker/features/ledger/presentation/entry_details_overlay.dart';

void main() {
  testWidgets(
    'header type control is centered beside the pill and creates a valid transfer',
    (tester) async {
      tester.view.physicalSize = const Size(393, 850);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);
      final db = AppDatabase.forTesting(NativeDatabase.memory());
      addTearDown(() async {
        await tester.pumpWidget(const SizedBox.shrink());
        await tester.pump(Duration.zero);
        await tester.runAsync(
          () => db.close().timeout(const Duration(seconds: 5)),
        );
      });
      final repository = LedgerRepository(db);
      final initial = await tester.runAsync(() async {
        await db
            .into(db.wallets)
            .insert(WalletsCompanion.insert(id: 'maya', name: 'Maya'));
        await repository.watch().first.timeout(const Duration(seconds: 5));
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
        return repository.watch().first.timeout(const Duration(seconds: 5));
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
          child: const MoneyTrackerApp(showOnboarding: false),
        ),
      );
      await tester.pumpAndSettle();
      final button = tester.getRect(
        find.byKey(const ValueKey('keypad-edit-type')),
      );
      final pill = tester.getRect(find.byKey(const ValueKey('summary-pill')));
      expect(button.center.dy, closeTo(pill.center.dy, .1));
      expect(button.left, greaterThanOrEqualTo(pill.right + 7));
      final control = find.byKey(const ValueKey('keypad-edit-type'));
      EntryKind symbol() => tester
          .widget<TransactionTypeSymbol>(
            find.descendant(
              of: control,
              matching: find.byType(TransactionTypeSymbol),
            ),
          )
          .kind;
      expect(symbol(), EntryKind.expense);
      final caret = find.byKey(const ValueKey('amount-caret'));
      final editor = find.byKey(const ValueKey('keypad-amount'));
      final caretBefore = tester.getRect(caret);
      final editorBefore = tester.getRect(editor);
      await tester.tap(control);
      await tester.pump();
      for (final ms in [20, 50, 100]) {
        await tester.pump(Duration(milliseconds: ms));
        expect(find.byKey(const ValueKey('amount-caret')), findsOneWidget);
        expect(tester.getRect(caret), caretBefore);
        expect(tester.getRect(editor), editorBefore);
      }
      await tester.pumpAndSettle();
      expect(symbol(), EntryKind.income);
      expect(find.byKey(const ValueKey('entry-type-panel')), findsNothing);
      await tester.tap(control);
      await tester.pumpAndSettle();
      expect(symbol(), EntryKind.expense);
      expect(find.byKey(const ValueKey('entry-type-panel')), findsNothing);
      await tester.tap(find.byKey(const ValueKey('key-1')));
      await tester.tap(find.byKey(const ValueKey('key-2')));
      await tester.pumpAndSettle();
      final filledCaret = tester.getRect(caret);
      final cursor = tester
          .widget<AmountEditor>(find.byType(AmountEditor))
          .input
          .cursor;
      await tester.tap(control);
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 100));
      expect(tester.getRect(caret), filledCaret);
      expect(
        tester.widget<AmountEditor>(find.byType(AmountEditor)).input.cursor,
        cursor,
      );
      expect(tester.widget<Text>(editor).data, '12');
      await tester.tap(control);
      await tester.pumpAndSettle();
      await tester.longPress(find.byKey(const ValueKey('key-backspace')));
      await tester.pumpAndSettle();
      await chooseType(tester, 'transfer');
      expect(symbol(), EntryKind.transfer); // holding must not also invoke tap

      expect(find.text('Overall balance'), findsOneWidget);
      await tester.tap(find.byKey(const ValueKey('key-5')));
      await tester.pumpAndSettle();
      expect(
        tester.widget<ConfirmKey>(find.byType(ConfirmKey)).onPressed,
        isNull,
      );
      await tester.longPress(find.byKey(const ValueKey('keypad-edit-type')));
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
      await tester.tap(control);
      await tester.pumpAndSettle();
      expect(symbol(), EntryKind.expense);
      expect(find.byKey(const ValueKey('entry-type-panel')), findsNothing);
      expect(tester.takeException(), isNull);
      await tester.pumpWidget(const SizedBox.shrink());
      await tester.pump(Duration.zero);
    },
    timeout: const Timeout(Duration(seconds: 45)),
  );
}
