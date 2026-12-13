import 'package:flutter_test/flutter_test.dart';
import 'package:money_tracker/features/ledger/domain/transaction_search.dart';

void main() {
  final record = TransactionSearchDocument(
    id: 'a',
    kind: 'expense',
    walletId: 'cash',
    destinationId: null,
    occurredAt: DateTime(2026, 12, 13, 23, 59),
    text: 'Lunch food cash ₱1,250.50 -1250.50 2026-12-13',
  );
  final transfer = TransactionSearchDocument(
    id: 'b',
    kind: 'transfer',
    walletId: 'cash',
    destinationId: 'bank',
    occurredAt: DateTime(2026, 12, 14),
    text: 'Transfer cash archived bank 500.00',
  );
  test('search combines tokens and normalizes amounts/case/signs', () {
    expect(
      TransactionSearchCriteria(query: 'FOOD cash 1,250.50').matches(record),
      isTrue,
    );
    expect(
      TransactionSearchCriteria(query: '₱1,250.50').matches(record),
      isTrue,
    );
    expect(
      TransactionSearchCriteria(query: '−1250.50').matches(record),
      isTrue,
    );
    expect(
      TransactionSearchCriteria(query: 'food salary').matches(record),
      isFalse,
    );
    expect(TransactionSearchCriteria(query: ' ').matches(record), isTrue);
  });
  test('filters combine and match both sides of transfers', () {
    expect(TransactionSearchCriteria(kind: 'income').matches(record), isFalse);
    expect(
      TransactionSearchCriteria(
        kind: 'transfer',
        walletId: 'bank',
      ).matches(transfer),
      isTrue,
    );
    expect(
      TransactionSearchCriteria(walletId: 'cash').matches(transfer),
      isTrue,
    );
    expect(
      TransactionSearchCriteria(walletId: 'other').matches(transfer),
      isFalse,
    );
  });
  test(
    'date ranges include the entire final local day and exclude the next',
    () {
      final criteria = TransactionSearchCriteria(
        start: DateTime(2026, 12, 13),
        end: DateTime(2026, 12, 13),
      );
      expect(criteria.matches(record), isTrue);
      expect(criteria.matches(transfer), isFalse);
      expect(
        TransactionSearchCriteria(start: DateTime(2026, 12, 14))
            .matches(record),
        isFalse,
      );
    },
  );
}
