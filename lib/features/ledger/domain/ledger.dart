import '../../../core/money.dart';

enum EntryKind { expense, income, transfer }

class SplitItem {
  const SplitItem({
    required this.name,
    required this.amount,
    required this.categoryId,
  });
  final String name;
  final int amount;
  final String categoryId;
}

class EntryDraft {
  const EntryDraft({
    required this.kind,
    required this.walletId,
    required this.amount,
    required this.title,
    required this.occurredAt,
    this.destinationId,
    this.items = const [],
  });
  final EntryKind kind;
  final String walletId;
  final String? destinationId;
  final int amount;
  final String title;
  final DateTime occurredAt;
  final List<SplitItem> items;

  void validate() {
    if (title.trim().isEmpty || title.length > 120) {
      throw ArgumentError('Enter a title of 1–120 characters.');
    }
    if (amount <= 0 || amount > Money.maxMinor) {
      throw ArgumentError('Invalid amount.');
    }
    if (kind == EntryKind.transfer) {
      if (destinationId == null ||
          destinationId == walletId ||
          items.isNotEmpty) {
        throw ArgumentError(
          'A transfer needs two different wallets and no category items.',
        );
      }
    } else {
      var remaining = amount;
      if (destinationId != null || items.isEmpty) {
        throw ArgumentError('Income and expenses need category items.');
      }
      for (final item in items) {
        if (item.amount <= 0 ||
            item.amount > remaining ||
            item.name.trim().isEmpty) {
          throw ArgumentError(
            'Item amounts must be positive and equal the transaction total.',
          );
        }
        remaining -= item.amount;
      }
      if (remaining != 0) {
        throw ArgumentError('Item amounts must equal the transaction total.');
      }
    }
  }
}
