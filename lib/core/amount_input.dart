import 'money.dart';

/// Decimal entry only. All persisted calculations use integer centavos.
class AmountInput {
  String text = '0';
  String? message;
  int? get minor {
    try {
      return Money.parse(text.endsWith('.') ? '${text}0' : text);
    } on FormatException {
      return null;
    }
  }

  void clear() {
    text = '0';
    message = null;
  }

  void press(String key) {
    message = null;
    if (key == 'C') {
      clear();
      return;
    }
    if (key == 'backspace') {
      text = text.length <= 1 ? '0' : text.substring(0, text.length - 1);
      return;
    }
    if (key == '.') {
      if (!text.contains('.')) {
        text += '.';
      } else {
        message = 'Only one decimal point is allowed.';
      }
      return;
    }
    if (!RegExp(r'^\d$').hasMatch(key)) return;
    if (text.contains('.') && text.split('.').last.length >= 2) {
      message = 'Use up to two decimal places.';
      return;
    }
    if (text.replaceAll('.', '').length >= 15) {
      message = 'Amount has reached the input limit.';
      return;
    }
    text = text == '0' ? key : text + key;
    if (minor == null) {
      message = text.replaceAll('.', '').replaceAll('0', '').isEmpty
          ? 'Enter an amount greater than zero.'
          : 'Amount exceeds the supported range.';
    }
  }
}
