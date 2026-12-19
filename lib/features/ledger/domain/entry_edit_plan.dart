import 'ledger.dart';

/// Compatibility for old breakdowns after removing itemization from the UI.
class EntryEditPlan {
  EntryEditPlan({
    this.originalKind,
    this.originalAmount,
    this.originalTitle,
    List<SplitItem> originalItems = const [],
  }) : originalItems = List.unmodifiable(originalItems);
  final EntryKind? originalKind;
  final int? originalAmount;
  final String? originalTitle;
  final List<SplitItem> originalItems;

  /// Storage needs a title, but the editor need not echo its generic type.
  String get initialNote {
    final title = originalTitle;
    if (title == null ||
        EntryKind.values.any(
          (kind) => kind.name == title.trim().toLowerCase(),
        )) {
      return '';
    }
    return title;
  }

  bool get hasBreakdown =>
      originalItems.length > 1 ||
      (originalItems.length == 1 && originalItems.single.name != originalTitle);
  String? get commonCategory {
    final categories = originalItems.map((i) => i.categoryId).toSet();
    return categories.length == 1 ? categories.single : null;
  }

  bool replacesBreakdown({
    required EntryKind kind,
    required int amount,
    required bool categoryChanged,
  }) =>
      hasBreakdown &&
      (kind != originalKind || amount != originalAmount || categoryChanged);

  EntryDraft draft({
    required EntryKind kind,
    required String walletId,
    String? destinationId,
    required int amount,
    required String title,
    required DateTime date,
    String? categoryId,
    required bool categoryChanged,
  }) {
    final keepDefault =
        kind == originalKind && originalTitle != null && initialNote.isEmpty;
    final name = title.trim().isEmpty
        ? (keepDefault ? originalTitle! : kind.name)
        : title.trim();
    final preserve =
        hasBreakdown &&
        !replacesBreakdown(
          kind: kind,
          amount: amount,
          categoryChanged: categoryChanged,
        );
    final result = EntryDraft(
      kind: kind,
      walletId: walletId,
      destinationId: kind == EntryKind.transfer ? destinationId : null,
      amount: amount,
      title: name,
      occurredAt: date,
      items: kind == EntryKind.transfer
          ? const []
          : preserve
          ? originalItems
          : [SplitItem(name: name, amount: amount, categoryId: categoryId)],
    );
    result.validate();
    return result;
  }
}
