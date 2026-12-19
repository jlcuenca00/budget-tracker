import 'package:flutter_test/flutter_test.dart';
import 'package:money_tracker/features/ledger/data/database.dart';
import 'package:money_tracker/features/ledger/data/ledger_repository.dart';

void main() {
  test('indexed amounts conserve transfers and group local days/months', () {
    Entry entry(
      String id,
      String kind,
      String wallet,
      int amount,
      DateTime date, {
      String? to,
    }) => Entry(
      id: id,
      kind: kind,
      walletId: wallet,
      destinationId: to,
      amount: amount,
      title: id,
      occurredAt: date.millisecondsSinceEpoch,
      createdAt: date.millisecondsSinceEpoch,
    );
    final entries = [
      entry('income', 'income', 'cash', 10000, DateTime(2026, 12, 1)),
      entry(
        'transfer',
        'transfer',
        'cash',
        2500,
        DateTime(2026, 12, 1),
        to: 'bank',
      ),
      entry('expense', 'expense', 'bank', 500, DateTime(2026, 12, 2)),
      entry('old', 'expense', 'cash', 100, DateTime(2026, 11, 30)),
    ];
    final snapshot = LedgerSnapshot(
      const [
        Wallet(id: 'cash', name: 'Cash', currency: 'PHP', archived: 0),
        Wallet(id: 'bank', name: 'Bank', currency: 'PHP', archived: 1),
      ],
      const [],
      entries,
      const [],
    );
    expect(snapshot.balance('cash'), 7400);
    expect(snapshot.balance('bank'), 2000);
    expect(snapshot.totalBalance, 9400);
    expect(snapshot.expensesOn(DateTime(2026, 12, 2)), 500);
    expect(snapshot.inMonth(DateTime(2026, 12)).map((e) => e.id), [
      'income',
      'transfer',
      'expense',
    ]);
    expect(snapshot.activeWallets.map((w) => w.id), ['cash']);
    expect(identical(snapshot.walletsById, snapshot.walletsById), isTrue);
    expect(() => snapshot.walletsById.clear(), throwsUnsupportedError);
    final changed = LedgerSnapshot(
      snapshot.wallets,
      snapshot.categories,
      entries.take(2).toList(),
      snapshot.items,
    );
    expect(changed.totalBalance, 10000);
    expect(snapshot.totalBalance, 9400);
  });

  test('const empty snapshots and missing lookup IDs are safe', () {
    const empty = LedgerSnapshot([], [], [], []);
    expect(empty.totalBalance, 0);
    expect(empty.balance('missing'), 0);
    expect(empty.itemsForEntry('missing'), isEmpty);
    expect(empty.inMonth(DateTime(2026, 12)), isEmpty);
  });
}
