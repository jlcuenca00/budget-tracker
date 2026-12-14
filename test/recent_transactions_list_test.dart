import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:money_tracker/features/ledger/data/database.dart';
import 'package:money_tracker/features/ledger/presentation/recent_transactions_list.dart';

void main() {
  testWidgets(
    'committed removal closes the gap and Undo restores bottom ordering',
    (tester) async {
      final entries = [
        for (var i = 0; i < 3; i++)
          Entry(
            id: '$i',
            kind: 'expense',
            walletId: 'cash',
            amount: 500,
            title: '$i',
            occurredAt: 3 - i,
            createdAt: i,
          ),
      ];
      final controller = ScrollController();
      final values = ValueNotifier(entries);
      addTearDown(controller.dispose);
      addTearDown(values.dispose);
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: SizedBox(
              height: 400,
              child: ValueListenableBuilder<List<Entry>>(
                valueListenable: values,
                builder: (_, rows, _) => RecentTransactionsList(
                  entries: rows,
                  controller: controller,
                  rowBuilder: (e) => SizedBox(
                    height: 64,
                    child: Text('row-${e.id}', key: ValueKey(e.id)),
                  ),
                ),
              ),
            ),
          ),
        ),
      );
      final before = tester.getTopLeft(find.byKey(const ValueKey('1'))).dy;
      values.value = [entries[0], entries[2]];
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 40));
      expect(find.byKey(const ValueKey('deleted-red-1')), findsOneWidget);
      expect(
        find.byKey(const ValueKey('1')),
        findsNothing,
      ); // Only the measured red placeholder remains; no hidden row subtree.
      await tester.pump(const Duration(milliseconds: 120));
      expect(find.byKey(const ValueKey('deleted-red-1')), findsOneWidget);
      await tester.pump(const Duration(milliseconds: 340));
      expect(find.byKey(const ValueKey('deleted-red-1')), findsNothing);
      await tester.pumpAndSettle();
      expect(find.byKey(const ValueKey('1')), findsNothing);
      values.value = entries;
      await tester.pumpAndSettle();
      expect(tester.getTopLeft(find.byKey(const ValueKey('1'))).dy, before);
      expect(
        tester.getTopLeft(find.byKey(const ValueKey('0'))).dy,
        greaterThan(tester.getTopLeft(find.byKey(const ValueKey('2'))).dy),
      );
      values.value = [];
      await tester.pumpAndSettle();
      expect(
        find.text('No transactions yet. Enter an amount to begin.'),
        findsOneWidget,
      );
      expect(tester.takeException(), isNull);
    },
  );
}
