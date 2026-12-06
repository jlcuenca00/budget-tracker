import 'money.dart';

/// Decimal entry only. All persisted calculations use integer centavos.
class AmountInput {
  String text = '0';
  int? get minor {
    try {
      return Money.parse(text.endsWith('.') ? '${text}0' : text);
    } on FormatException {
      return null;
    }
  }

  void clear() => text = '0';
  void press(String key) {
    if (key == 'C') {
      clear();
      return;
    }
    if (key == 'backspace') {
      text = text.length <= 1 ? '0' : text.substring(0, text.length - 1);
      return;
    }
    if (key == '.') {
      if (!text.contains('.')) text += '.';
      return;
    }
    if (!RegExp(r'^\d$').hasMatch(key)) return;
    if (text.contains('.') && text.split('.').last.length >= 2) return;
    if (text.replaceAll('.', '').length >= 15) return;
    text = text == '0' ? key : text + key;
  }
}
