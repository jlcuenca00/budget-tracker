import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:money_tracker/features/ledger/data/database.dart';
import 'package:money_tracker/features/ledger/data/ledger_repository.dart';
import 'package:money_tracker/features/ledger/presentation/transaction_search_panel.dart';

LedgerSnapshot fixture({int extra = 0}) => LedgerSnapshot(
  const [
    Wallet(id: 'cash', name: 'Cash', currency: 'PHP', archived: 0),
    Wallet(id: 'bank', name: 'Old bank', currency: 'PHP', archived: 1),
  ],
  const [Category(id: 'food', name: 'Groceries', kind: 'expense', archived: 0)],
  [
    Entry(
      id: 'lunch',
      kind: 'expense',
      walletId: 'cash',
      amount: 125050,
      title: 'Lunch',
      occurredAt: DateTime(2026, 12, 13, 23, 59).millisecondsSinceEpoch,
      createdAt: 3,
    ),
    Entry(
      id: 'transfer',
      kind: 'transfer',
      walletId: 'cash',
      destinationId: 'bank',
      amount: 50000,
      title: 'Move money',
      occurredAt: DateTime(2026, 12, 12).millisecondsSinceEpoch,
      createdAt: 2,
    ),
    Entry(
      id: 'income',
      kind: 'income',
      walletId: 'cash',
      amount: 200000,
      title: 'Allowance',
      occurredAt: DateTime(2026, 12, 11).millisecondsSinceEpoch,
      createdAt: 1,
    ),
    for (var i = 0; i < extra; i++)
      Entry(
        id: 'extra-$i',
        kind: 'expense',
        walletId: 'cash',
        amount: 100,
        title: 'Extra $i',
        occurredAt: 1,
        createdAt: i,
      ),
  ],
  const [
    EntryItem(
      id: 'item',
      entryId: 'lunch',
      name: 'Lunch',
      amount: 125050,
      categoryId: 'food',
    ),
  ],
);

void main() {
  testWidgets(
    'search matches categories, formatted amounts, dates and archived transfer wallets',
    (tester) async {
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: TransactionSearchPanel(
              data: fixture(),
              onBack: () {},
              rowBuilder: (e) => SizedBox(
                height: 56,
                child: Text(e.title, key: ValueKey('result-${e.id}')),
              ),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();
      final field = find.byKey(const ValueKey('history-search'));
      expect(find.byTooltip('Add transaction'), findsNothing);
      await tester.enterText(field, 'groceries');
      await tester.pumpAndSettle();
      expect(find.byKey(const ValueKey('result-lunch')), findsOneWidget);
      expect(find.byKey(const ValueKey('result-transfer')), findsNothing);
      await tester.enterText(field, '₱1,250.50 cash');
      await tester.pumpAndSettle();
      expect(find.byKey(const ValueKey('result-lunch')), findsOneWidget);
      await tester.enterText(field, '2026-12-13');
      await tester.pumpAndSettle();
      expect(find.byKey(const ValueKey('result-lunch')), findsOneWidget);
      await tester.enterText(field, 'no such entry');
      await tester.pumpAndSettle();
      expect(find.text('No matching transactions'), findsOneWidget);
      await tester.ensureVisible(find.text('Clear all'));
      await tester.tap(find.text('Clear all'));
      await tester.pumpAndSettle();
      await tester.ensureVisible(
        find.byKey(const ValueKey('search-wallet-filter')),
      );
      await tester.tap(find.byKey(const ValueKey('search-wallet-filter')));
      await tester.pumpAndSettle();
      expect(find.text('Old bank · archived'), findsOneWidget);
      await tester.tap(find.byKey(const ValueKey('search-filter-bank')));
      await tester.pumpAndSettle();
      expect(find.byKey(const ValueKey('result-transfer')), findsOneWidget);
      expect(find.byKey(const ValueKey('result-lunch')), findsNothing);
      await tester.tap(find.byKey(const ValueKey('search-kind-filter')));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const ValueKey('search-filter-income')));
      await tester.pumpAndSettle();
      expect(find.text('No matching transactions'), findsOneWidget);
      expect(tester.takeException(), isNull);
    },
  );
  testWidgets(
    'search builds result rows lazily with large text and a short keyboard viewport',
    (tester) async {
      tester.view.physicalSize = const Size(320, 480);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);
      var built = 0;
      await tester.pumpWidget(
        MaterialApp(
          builder: (context, child) => MediaQuery(
            data: MediaQuery.of(context)
                .copyWith(textScaler: const TextScaler.linear(2)),
            child: child!,
          ),
          home: Scaffold(
            body: TransactionSearchPanel(
              data: fixture(extra: 1000),
              onBack: () {},
              rowBuilder: (e) {
                built++;
                return SizedBox(height: 56, child: Text(e.title));
              },
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();
      expect(built, lessThan(60));
      expect(tester.takeException(), isNull);
      await tester.enterText(
        find.byKey(const ValueKey('history-search')),
        'nothing matches',
      );
      await tester.pumpAndSettle();
      expect(find.text('No matching transactions'), findsOneWidget);
      expect(tester.takeException(), isNull);
    },
  );
}
