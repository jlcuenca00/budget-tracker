import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:money_tracker/features/ledger/data/database.dart';
import 'package:money_tracker/features/ledger/presentation/recent_transactions_list.dart';

Entry entry(String id) => Entry(
  id: id,
  kind: 'expense',
  walletId: 'cash',
  amount: 500,
  title: 'Expense',
  occurredAt: 1,
  createdAt: 1,
);
void main() {
  for (final reduced in [false, true]) {
    testWidgets(
      'committed removals collapse, edits reorder and empty state works (reduced=$reduced)',
      (tester) async {
        final scroll = ScrollController();
        addTearDown(scroll.dispose);
        Widget screen(List<String> ids) => MaterialApp(
          builder: (context, child) => MediaQuery(
            data: MediaQuery.of(context).copyWith(disableAnimations: reduced),
            child: child!,
          ),
          home: Scaffold(
            body: RecentTransactionsList(
              entries: ids.map(entry).toList(),
              controller: scroll,
              rowBuilder: (e) => SizedBox(
                key: ValueKey('body-${e.id}'),
                height: 56,
                child: Text(e.id),
              ),
            ),
          ),
        );
        await tester.pumpWidget(screen(['a', 'b', 'c']));
        await tester.pumpWidget(screen(['a', 'c']));
        if (!reduced) {
          expect(find.text('b'), findsOneWidget);
          await tester.pump(const Duration(milliseconds: 110));
          final collapse = find.ancestor(
            of: find.text('b'),
            matching: find.byType(SizeTransition),
          );
          final height = tester.getSize(collapse.first).height;
          expect(height, greaterThan(0));
          expect(height, lessThan(56));
        }
        await tester.pumpAndSettle();
        expect(find.text('b'), findsNothing);
        await tester.pumpWidget(screen(['c', 'new', 'a']));
        await tester.pumpAndSettle();
        expect(find.text('c'), findsOneWidget);
        expect(find.text('new'), findsOneWidget);
        expect(find.text('a'), findsOneWidget);
        await tester.pumpWidget(screen([]));
        await tester.pumpAndSettle();
        expect(
          find.text('No transactions yet. Enter an amount to begin.'),
          findsOneWidget,
        );
        expect(tester.takeException(), isNull);
        await tester.pumpWidget(const SizedBox.shrink());
      },
    );
  }
}
