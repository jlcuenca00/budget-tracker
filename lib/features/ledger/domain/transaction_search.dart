/// Pre-indexed search text; no database or widget work on each keystroke.
class TransactionSearchDocument {
  TransactionSearchDocument({
    required this.id,
    required this.kind,
    required this.walletId,
    this.destinationId,
    required this.occurredAt,
    required String text,
  }) : text = normalize(text);
  final String id, kind, walletId, text;
  final String? destinationId;
  final DateTime occurredAt;
  static String normalize(String value) =>
      value.toLowerCase().replaceAll(',', '').replaceAll('−', '-');
}

class TransactionSearchCriteria {
  TransactionSearchCriteria({
    this.query = '',
    this.kind,
    this.walletId,
    this.start,
    this.end,
  }) : _words = TransactionSearchDocument.normalize(query)
           .trim()
           .split(RegExp(r'\s+'))
           .where((s) => s.isNotEmpty)
           .toList(),
       _startBoundary = start == null
           ? null
           : DateTime(start.year, start.month, start.day),
       _endBoundary = end == null
           ? null
           : DateTime(end.year, end.month, end.day + 1);
  final List<String> _words;
  final DateTime? _startBoundary, _endBoundary;
  final String query;
  final String? kind, walletId;
  final DateTime? start, end;

  bool matches(TransactionSearchDocument document) {
    if (kind != null && document.kind != kind) return false;
    if (walletId != null &&
        document.walletId != walletId &&
        document.destinationId != walletId) {
      return false;
    }
    if (_startBoundary != null &&
        document.occurredAt.isBefore(_startBoundary)) {
      return false;
    }
    if (_endBoundary != null && !document.occurredAt.isBefore(_endBoundary)) {
      return false;
    }
    return _words.every(document.text.contains);
  }
}
