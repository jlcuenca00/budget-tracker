import 'money.dart';

/// The chosen working effect; no amount-dependent trial selection remains.
enum BurstStyle { pixelPunch }

BurstStyle burstStyleForMinor(int amount) => BurstStyle.pixelPunch;

int burstDurationMillis(BurstStyle style) => 420;

/// Presentation only: no expense minus, no forced decimal places, no lost cents.
String burstAmountLabel(
  int minor, {
  required bool income,
  String symbol = '₱',
}) {
  var value = Money.format(minor.abs(), symbol: symbol);
  value = value
      .replaceFirst(RegExp(r'0+$'), '')
      .replaceFirst(RegExp(r'\.$'), '');
  return '${income ? '+' : ''}$value';
}
