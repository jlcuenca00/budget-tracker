import 'money.dart';

/// Decimal entry only. All persisted calculations use integer centavos.
class AmountInput {
  String text = '0';
  String? message;
  int _cursor = 0;
  int get cursor => _cursor.clamp(0, text == '0' ? 0 : text.length);

  void moveCursor(int offset) {
    _cursor = offset.clamp(0, text == '0' ? 0 : text.length);
  }

  int? get minor {
    try {
      return Money.parse(text.endsWith('.') ? '${text}0' : text);
    } on FormatException {
      return null;
    }
  }

  void clear() {
    text = '0';
    _cursor = 0;
    message = null;
  }

  void press(String key) {
    message = null;
    if (key == 'C') {
      clear();
      return;
    }
    final source = text == '0' ? '' : text;
    final position = cursor;
    String candidate;
    int next;
    if (key == 'backspace') {
      if (position == 0) return;
      candidate =
          source.substring(0, position - 1) + source.substring(position);
      next = position - 1;
    } else {
      if (key != '.' && !RegExp(r'^\d$').hasMatch(key)) return;
      if (key == '.' && source.contains('.')) {
        message = 'Only one decimal point is allowed.';
        return;
      }
      candidate =
          source.substring(0, position) + key + source.substring(position);
      next = position + 1;
      if (candidate.replaceAll('.', '').length > 15) {
        message = 'Amount has reached the input limit.';
        return;
      }
      if (candidate.contains('.') && candidate.split('.').last.length > 2) {
        message = 'Use up to two decimal places.';
        return;
      }
    }
    if (candidate.startsWith('.')) {
      candidate = '0$candidate';
      next++;
    }
    text = candidate.isEmpty ? '0' : candidate;
    _cursor = text == '0' ? 0 : next;
    if (minor == null && candidate.isNotEmpty) {
      message = text.replaceAll('.', '').replaceAll('0', '').isEmpty
          ? 'Enter an amount greater than zero.'
          : 'Amount exceeds the supported range.';
    }
  }
}
