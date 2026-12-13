/// Money is always stored in integer centavos. No floating point arithmetic.
abstract final class Money {
  static const maxMinor = 900000000000000;

  static int parse(String input) {
    final value = input.trim();
    if (!RegExp(r'^\d+(\.\d{1,2})?$').hasMatch(value)) {
      throw const FormatException(
        'Use a positive amount with up to 2 decimals.',
      );
    }
    final parts = value.split('.');
    final whole = int.tryParse(parts[0]);
    if (whole == null || whole > maxMinor ~/ 100) {
      throw const FormatException('Amount exceeds the supported range.');
    }
    final amount =
        whole * 100 +
        (parts.length == 2 ? int.parse(parts[1].padRight(2, '0')) : 0);
    if (amount <= 0 || amount > maxMinor) {
      throw const FormatException(
        'Enter an amount greater than zero and within the supported range.',
      );
    }
    return amount;
  }

  /// Summary balances omit .00, but never hide meaningful centavos.
  static String formatBalance(int minor, {String symbol = '₱'}) {
    final value = format(minor, symbol: symbol);
    return minor % 100 == 0 ? value.substring(0, value.length - 3) : value;
  }

  static String format(int minor, {String symbol = '₱'}) {
    final absolute = minor.abs();
    final whole = (absolute ~/ 100).toString().replaceAllMapped(
      RegExp(r'(\d)(?=(\d{3})+(?!\d))'),
      (match) => '${match[1]},',
    );
    return '${minor < 0 ? '−' : ''}$symbol$whole.${(absolute % 100).toString().padLeft(2, '0')}';
  }
}
