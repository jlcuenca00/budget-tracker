import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:money_tracker/features/ledger/data/database.dart';
import 'package:money_tracker/features/ledger/presentation/transaction_row.dart';

void main() {
  testWidgets(
    'tap and cancelled swipes do nothing; edit and delete are separate',
    (tester) async {
      var edits = 0, deletes = 0;
      final entry = Entry(
        id: 'a',
        kind: 'expense',
        walletId: 'cash',
        amount: 500,
        title: 'Parking',
        occurredAt: DateTime(2026, 12, 13, 8, 30).millisecondsSinceEpoch,
        createdAt: 1,
      );
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: TransactionRow(
              entry: entry,
              wallet: 'Cash',
              onEdit: () => edits++,
              onDetails: () {},
              onDelete: () async {
                deletes++;
              },
            ),
          ),
        ),
      );
      expect(find.text('₱5'), findsOneWidget);
      expect(find.text('−₱5.00'), findsNothing);
      expect(find.text('−'), findsOneWidget);
      expect(find.byIcon(Icons.north_east_rounded), findsNothing);
      expect(
        tester.getRect(find.byKey(const ValueKey('kind-a'))).left,
        greaterThan(
          tester
              .getRect(find.byKey(const ValueKey('transaction-amount-a')))
              .right,
        ),
      );
      final row = find.byType(Dismissible);
      await tester.tap(row);
      await tester.pumpAndSettle();
      expect(edits, 0);
      final gesture = await tester.startGesture(tester.getCenter(row));
      await gesture.moveBy(const Offset(35, 0));
      await gesture.cancel();
      await tester.pumpAndSettle();
      expect(edits, 0);
      await tester.drag(row, const Offset(600, 0));
      await tester.pumpAndSettle();
      expect(edits, 1);
      expect(row, findsOneWidget);
      await tester.drag(row, const Offset(-600, 0));
      await tester.pumpAndSettle();
      expect(deletes, 0);
      await tester.tap(find.widgetWithText(TextButton, 'Delete'));
      await tester.pumpAndSettle();
      expect(deletes, 1);
      expect(tester.takeException(), isNull);
    },
  );
}
