import 'package:material_ui/material_ui.dart';

import '../core/currencies.dart';

/// Currency affects presentation only; persisted hundredths never change.
class CurrencyScope extends InheritedWidget {
  const CurrencyScope({
    super.key,
    required this.currency,
    required super.child,
  });
  final CurrencyInfo currency;
  static CurrencyInfo of(BuildContext context) =>
      context.dependOnInheritedWidgetOfExactType<CurrencyScope>()?.currency ??
      Currencies.find('PHP');
  @override
  bool updateShouldNotify(CurrencyScope oldWidget) =>
      currency.code != oldWidget.currency.code;
}
