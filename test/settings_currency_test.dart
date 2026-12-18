import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:money_tracker/app/providers.dart';
import 'package:money_tracker/features/ledger/data/database.dart';
import 'package:money_tracker/features/ledger/data/ledger_repository.dart';
import 'package:money_tracker/features/ledger/data/preferences_repository.dart';
import 'package:money_tracker/features/ledger/domain/ledger.dart';
import 'package:money_tracker/main.dart';
import 'package:money_tracker/features/ledger/presentation/currency_picker.dart';

import 'sketch_helpers.dart';

void main() {
  testWidgets(
    'currency search saves locally, relabels history and survives restart without ledger writes',
    (tester) async {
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
        await repository.watch().first;
        await repository.create(
          EntryDraft(
            kind: EntryKind.expense,
            walletId: 'cash',
            amount: 1234,
            title: 'Lunch',
            occurredAt: DateTime.now(),
            items: const [SplitItem(name: 'Lunch', amount: 1234)],
          ),
        );
        return repository.watch().first;
      });
      final changesBefore = await tester.runAsync(
        () => db.select(db.localChanges).get(),
      );
      Widget app(String key) => ProviderScope(
        key: ValueKey(key),
        overrides: [
          databaseProvider.overrideWithValue(db),
          ledgerProvider.overrideWith((_) => Stream.value(initial!)),
        ],
        child: const MoneyTrackerApp(showOnboarding: false),
      );
      await tester.pumpWidget(app('first'));
      await tester.runAsync(() => db.select(db.appSettings).get());
      await tester.pumpAndSettle();
      await openSetup(tester);
      expect(find.text('Currency'), findsNothing);
      expect(find.text('Motion'), findsNothing);
      final settingsButton = tester.widget<IconButton>(
        find.byKey(const ValueKey('open-settings')),
      );
      expect(settingsButton.style?.backgroundColor, isNull);
      await tester.tap(find.byTooltip('Close settings'));
      await tester.pumpAndSettle();
      await closeHistory(tester);
      await tester.tap(find.byKey(const ValueKey('open-finance')));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Currency'));
      await tester.pumpAndSettle();
      await tester.enterText(
        find.byKey(const ValueKey('currency-search')),
        'usd',
      );
      await tester.pumpAndSettle();
      expect(find.byKey(const ValueKey('currency-USD')), findsOneWidget);
      expect(find.byKey(const ValueKey('currency-PHP')), findsNothing);
      await tester.tap(find.byKey(const ValueKey('currency-USD')));
      final selected = await tester.runAsync(
        () =>
            PreferencesRepository(db)
                .watch()
                .firstWhere((p) => p.currency == 'USD')
                .timeout(const Duration(seconds: 5)),
      );
      expect(selected!.currency, 'USD');
      await tester.pumpAndSettle();
      await tester.binding.handlePopRoute();
      await tester.pumpAndSettle();
      await openHistory(tester);
      final label = find.byKey(
        ValueKey('transaction-amount-${initial!.entries.single.id}'),
      );
      expect(tester.widget<Text>(label).data, r'$12.34');
      final after = await tester.runAsync(() => repository.watch().first);
      expect(after!.entries, initial.entries);
      expect(after.items, initial.items);
      expect(after.wallets, initial.wallets);
      expect(
        await tester.runAsync(() => db.select(db.localChanges).get()),
        changesBefore,
      );
      await tester.pumpWidget(app('restart'));
      await tester.runAsync(() => db.select(db.appSettings).get());
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const ValueKey('key-5')));
      await tester.pumpAndSettle();
      expect(
        tester.widget<Text>(find.byKey(const ValueKey('amount-currency'))).data,
        r'−$',
      );
      expect(tester.takeException(), isNull);
    },
  );
  testWidgets(
    'failed currency preference save retains search and allows retry',
    (tester) async {
      final db = AppDatabase.forTesting(NativeDatabase.memory());
      addTearDown(() async {
        await tester.pumpWidget(const SizedBox.shrink());
        await tester.pump(Duration.zero);
        await tester.runAsync(
          () => db.close().timeout(const Duration(seconds: 5)),
        );
      });
      final store = _FailingPreferences(db);
      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            databaseProvider.overrideWithValue(db),
            preferencesRepositoryProvider.overrideWithValue(store),
            preferencesProvider.overrideWith(
              (_) => Stream.value(const AppPreferences()),
            ),
          ],
          child: MaterialApp(
            home: Scaffold(
              body: Builder(
                builder: (context) => TextButton(
                  onPressed: () => showCurrencyPicker(context),
                  child: const Text('Open currencies'),
                ),
              ),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();
      await tester.tap(find.text('Open currencies'));
      await tester.pumpAndSettle();
      await tester.enterText(
        find.byKey(const ValueKey('currency-search')),
        'usd',
      );
      await tester.pump();
      await tester.tap(find.byKey(const ValueKey('currency-USD')));
      await tester.pumpAndSettle();
      expect(
        find.text('Could not change currency. Try again.'),
        findsOneWidget,
      );
      expect(find.byKey(const ValueKey('currency-picker')), findsOneWidget);
      expect(
        tester
            .widget<TextField>(find.byKey(const ValueKey('currency-search')))
            .controller!
            .text,
        'usd',
      );
      await tester.tap(find.byKey(const ValueKey('currency-USD')));
      await tester.pumpAndSettle();
      expect(store.attempts, 2);
      expect(tester.takeException(), isNull);
    },
  );
}

class _FailingPreferences extends PreferencesRepository {
  _FailingPreferences(super.db);
  int attempts = 0;
  @override
  Future<void> setCurrency(String code) async {
    attempts++;
    throw StateError('Write failure');
  }
}
