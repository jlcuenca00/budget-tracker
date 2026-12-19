import 'sketch_helpers.dart';

import 'dart:async';

import 'package:drift/native.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:money_tracker/app/providers.dart';
import 'package:money_tracker/app/feedback.dart';
import 'package:money_tracker/app/widgets/pixel_burst.dart';
import 'package:money_tracker/features/ledger/data/database.dart';
import 'package:money_tracker/features/ledger/data/ledger_repository.dart';
import 'package:money_tracker/features/ledger/data/preferences_repository.dart';
import 'package:money_tracker/main.dart';

void main() {
  testWidgets(
    'keypad saves uncategorized expenses/income, remembers wallet and supports later editing',
    (tester) async {
      final db = AppDatabase.forTesting(NativeDatabase.memory());
      addTearDown(() async {
        await tester.pumpWidget(const SizedBox.shrink());
        await tester.pump(Duration.zero);
        await tester.runAsync(
          () => db.close().timeout(const Duration(seconds: 5)),
        );
      });
      final repo = LedgerRepository(db);
      final initial = await tester.runAsync(() async {
        await db
            .into(db.wallets)
            .insert(WalletsCompanion.insert(id: 'maya', name: 'Maya'));
        return repo.watch().first;
      });
      final updates = StreamController<LedgerSnapshot>.broadcast();
      addTearDown(updates.close);
      tester.view.physicalSize = const Size(390, 850);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);
      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            databaseProvider.overrideWithValue(db),
            ledgerProvider.overrideWith((ref) async* {
              yield initial!;
              yield* updates.stream;
            }),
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
      final amountDisplay = find.byKey(const ValueKey('keypad-amount'));
      expect(tester.widget<Text>(amountDisplay).data, '');
      await tester.tap(find.byKey(const ValueKey('key-5')));
      await tester.pump();
      await tester.tap(find.byKey(const ValueKey('key-backspace')));
      await tester.pump();
      expect(tester.widget<Text>(amountDisplay).data, '');
      expect(
        tester
            .widget<ColoredBox>(find.byKey(const ValueKey('caret-ink')))
            .color,
        isNot(Colors.transparent),
      );
      await tester.pump(const Duration(milliseconds: 500));
      expect(
        tester
            .widget<ColoredBox>(find.byKey(const ValueKey('caret-ink')))
            .color,
        Colors.transparent,
      );
      await chooseWallet(tester, 'maya');
      await tester.runAsync(() => db.select(db.appSettings).get());
      for (final key in ['1', '2', '5', '.', '5', '0']) {
        await tester.tap(find.byKey(ValueKey('key-$key')));
      }
      await tester.pump();
      await tester.tap(find.byKey(const ValueKey('keypad-save')));
      await tester.pump();
      // Keep wallet paint enabled while its handler guards a pending write.
      final wallet = tester.widget<IconButton>(
        find.byKey(const ValueKey('wallet-selector')),
      );
      expect(wallet.onPressed, isNotNull);
      await tester.tap(find.byKey(const ValueKey('wallet-selector')));
      await tester.pump();
      expect(find.byKey(const ValueKey('wallet-picker-panel')), findsNothing);
      await tester.tap(find.byKey(const ValueKey('keypad-save')));
      final saved = await tester.runAsync(
        () => repo
            .watch()
            .firstWhere((s) => s.entries.length == 1)
            .timeout(const Duration(seconds: 5)),
      );
      updates.add(saved!);
      await tester.pumpAndSettle();
      final effect = tester.getRect(
        find.byKey(const ValueKey('top-save-effect')),
      );
      final panel = tester.getRect(find.byKey(const ValueKey('entry-panel')));
      expect(effect.top, panel.top);
      expect(effect.bottom, lessThanOrEqualTo(panel.bottom));
      expect(
        find.descendant(
          of: find.byKey(const ValueKey('entry-panel')),
          matching: find.byType(PixelBurst),
        ),
        findsOneWidget,
      );
      expect(saved.entries.single.amount, 12550);
      expect(saved.entries.single.walletId, 'maya');
      expect(saved.items.single.categoryId, isNull);
      expect(
        tester.widget<Text>(find.byKey(const ValueKey('keypad-amount'))).data,
        '',
      );
      await openHistory(tester);
      expect(find.textContaining('Expense ₱125.50 · Maya'), findsNothing);
      await closeHistory(tester);
      await tester.pumpAndSettle();
      expect(find.text('Save'), findsNothing);
      expect(find.byTooltip('Edit last entry'), findsNothing);
      expect(find.byTooltip('Undo'), findsNothing);
      expect(find.byKey(const ValueKey('entry-recovery')), findsNothing);
      expect(find.byTooltip('Save expense'), findsOneWidget);
      expect(find.byTooltip('Choose wallet: Maya'), findsOneWidget);
      await chooseType(tester, 'income');
      for (final key in ['2', '0']) {
        await tester.tap(find.byKey(ValueKey('key-$key')));
      }
      await tester.pump();
      await tester.tap(find.byKey(const ValueKey('keypad-save')));
      final twice = await tester.runAsync(
        () => repo
            .watch()
            .firstWhere((s) => s.entries.length == 2)
            .timeout(const Duration(seconds: 5)),
      );
      updates.add(twice!);
      await tester.pumpAndSettle();
      expect(
        twice.entries.where((e) => e.kind == 'income').single.amount,
        2000,
      );
      expect(twice.balance('maya'), -10550);
      expect(tester.widget<PixelBurst>(find.byType(PixelBurst)).income, isTrue);
      expect(
        tester.getRect(find.byKey(const ValueKey('top-save-effect'))).bottom,
        lessThanOrEqualTo(
          tester.getRect(find.byKey(const ValueKey('entry-panel'))).bottom,
        ),
      );
      await openHistory(tester);
      expect(find.textContaining('Income ₱20.00 · Maya'), findsNothing);
      await closeHistory(tester);
      await tester.pumpAndSettle();
      // Later editing comes from Activity; the keypad needs no title/category steps.
      await openSetup(tester);
      await Scrollable.ensureVisible(
        tester.element(find.text('Search transactions').last),
        alignment: .5,
      );
      await tester.pumpAndSettle();
      await tester.tap(find.text('Search transactions').last);
      await tester.pumpAndSettle();
      final savedEntry = saved.entries.single;
      await tester.drag(
        find.byKey(ValueKey('swipe-${savedEntry.id}-0')),
        const Offset(340, 0),
      );
      await tester.pumpAndSettle();
      // The same custom keypad edits the original record, no separate amount field.
      FocusManager.instance.primaryFocus?.unfocus();
      await tester.pumpAndSettle();
      await tester.longPress(find.byKey(const ValueKey('key-backspace')));
      for (final digit in ['1', '3', '0']) {
        await tester.tap(find.byKey(ValueKey('key-$digit')));
        await tester.pump();
      }
      await tester.tap(find.byTooltip('Save changes'));
      final edited = await tester.runAsync(
        () => repo
            .watch()
            .firstWhere(
              (s) => s.entries.any(
                (e) => e.id == savedEntry.id && e.amount == 13000,
              ),
            )
            .timeout(const Duration(seconds: 5)),
      );
      updates.add(edited!);
      await tester.pumpAndSettle();
      expect(
        edited.entries
            .firstWhere((e) => e.id == saved.entries.single.id)
            .amount,
        13000,
      );
      expect(edited.balance('maya'), -11000);
      expect(tester.takeException(), isNull);
      await tester.pumpWidget(const SizedBox.shrink());
      await tester.pumpAndSettle();
    },
  );

  testWidgets('failed keypad save keeps input and plays no success effect', (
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
    final snapshot = await tester.runAsync(
      () => LedgerRepository(db).watch().first,
    );
    await tester.runAsync(
      () => db.customStatement(
        "CREATE TRIGGER fail_keypad BEFORE INSERT ON entries BEGIN SELECT RAISE(ABORT, 'failure'); END;",
      ),
    );
    tester.view.physicalSize = const Size(390, 850);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          databaseProvider.overrideWithValue(db),
          ledgerProvider.overrideWith((ref) => Stream.value(snapshot!)),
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
    await tester.tap(find.byKey(const ValueKey('key-5')));
    await tester.pump();
    await tester.tap(find.byKey(const ValueKey('keypad-save')));
    await tester.runAsync(() => db.select(db.entries).get());
    await tester.pumpAndSettle();
    expect(
      tester.widget<Text>(find.byKey(const ValueKey('keypad-amount'))).data,
      '5',
    );
    expect(find.textContaining('Not saved'), findsOneWidget);
    expect(
      tester
          .widget<FilledButton>(find.byKey(const ValueKey('keypad-save')))
          .onPressed,
      isNotNull,
    );
    expect(find.byType(PixelBurst), findsNothing);
    expect(await tester.runAsync(() => db.select(db.entries).get()), isEmpty);
    await tester.pumpWidget(const SizedBox.shrink());
    await tester.pumpAndSettle();
  });

  test(
    'feedback toggles independently suppress native sound and vibration',
    () async {
      final calls = <String>[];
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
          .setMockMethodCallHandler(
            const MethodChannel('money_tracker/feedback'),
            (call) async {
              calls.add('audio:${call.arguments}');
              return null;
            },
          );
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
          .setMockMethodCallHandler(SystemChannels.platform, (call) async {
            calls.add(call.method);
            return null;
          });
      addTearDown(() {
        TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
            .setMockMethodCallHandler(
              const MethodChannel('money_tracker/feedback'),
              null,
            );
        TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
            .setMockMethodCallHandler(SystemChannels.platform, null);
      });
      await GameFeedback.play(
        const AppPreferences(sound: false, haptics: false),
        'expense',
      );
      expect(calls, isEmpty);
      await GameFeedback.play(
        const AppPreferences(sound: true, haptics: false),
        'income',
      );
      expect(calls, ['audio:income']);
      calls.clear();
      await GameFeedback.play(
        const AppPreferences(sound: false, haptics: true),
        'tap',
      );
      expect(calls, ['HapticFeedback.vibrate']);
    },
  );
}
