import 'package:flutter_test/flutter_test.dart';
import 'package:money_tracker/features/ledger/domain/entry_edit_plan.dart';
import 'package:money_tracker/features/ledger/domain/ledger.dart';

void main() {
  final original = EntryEditPlan(
    originalKind: EntryKind.expense,
    originalAmount: 305,
    originalTitle: 'Shopping',
    originalItems: const [
      SplitItem(name: 'Food', amount: 101, categoryId: 'food'),
      SplitItem(name: 'Clothes', amount: 204, categoryId: 'shopping'),
    ],
  );
  test('metadata changes retain every original item and exact cents', () {
    final draft = original.draft(
      kind: EntryKind.expense,
      walletId: 'maya',
      amount: 305,
      title: 'Renamed',
      date: DateTime(2026, 12, 13, 9, 27),
      categoryChanged: false,
    );
    expect(draft.items.map((i) => '${i.name}:${i.amount}:${i.categoryId}'), [
      'Food:101:food',
      'Clothes:204:shopping',
    ]);
    expect(draft.walletId, 'maya');
    expect(draft.title, 'Renamed');
    expect(draft.occurredAt.minute, 27);
  });
  test('aggregate changes explicitly produce one valid record', () {
    expect(
      original.replacesBreakdown(
        kind: EntryKind.expense,
        amount: 450,
        categoryChanged: false,
      ),
      isTrue,
    );
    final draft = original.draft(
      kind: EntryKind.expense,
      walletId: 'cash',
      amount: 450,
      title: 'Shopping',
      date: DateTime(2026),
      categoryId: 'food',
      categoryChanged: true,
    );
    expect(draft.items.length, 1);
    expect(draft.items.single.amount, 450);
    expect(draft.items.single.categoryId, 'food');
    expect(original.originalItems.length, 2);
  });
  test('transfer conversion has no category items and validates wallets', () {
    final draft = original.draft(
      kind: EntryKind.transfer,
      walletId: 'cash',
      destinationId: 'maya',
      amount: 305,
      title: 'Move',
      date: DateTime(2026),
      categoryChanged: true,
    );
    expect(draft.items, isEmpty);
    expect(draft.destinationId, 'maya');
    expect(
      () => original.draft(
        kind: EntryKind.transfer,
        walletId: 'cash',
        destinationId: 'cash',
        amount: 305,
        title: 'Move',
        date: DateTime(2026),
        categoryChanged: true,
      ),
      throwsArgumentError,
    );
  });
  test('type defaults stay out of notes without rewriting stored labels', () {
    for (final kind in EntryKind.values) {
      final label = '${kind.name[0].toUpperCase()}${kind.name.substring(1)}';
      final plan = EntryEditPlan(
        originalKind: kind,
        originalAmount: 500,
        originalTitle: label,
      );
      expect(plan.initialNote, '');
      final draft = plan.draft(
        kind: kind,
        walletId: 'cash',
        destinationId: 'maya',
        amount: 500,
        title: '',
        date: DateTime(2026),
        categoryChanged: true,
      );
      expect(draft.title, label);
    }
    final custom = EntryEditPlan(
      originalKind: EntryKind.expense,
      originalTitle: 'Bus fare',
    );
    expect(custom.initialNote, 'Bus fare');
  });
}
