import '../currency_scope.dart';

import 'package:material_ui/material_ui.dart';

import '../motion.dart';

/// Shows exact settled money. Movement never changes the underlying amount.
class AnimatedMoney extends StatelessWidget {
  const AnimatedMoney({super.key, required this.amount, required this.style});

  final int amount;
  final TextStyle style;

  @override
  Widget build(BuildContext context) {
    final label = CurrencyScope.of(context).formatBalance(amount);
    final text = Text(label, key: ValueKey(amount), style: style);
    return Semantics(
      label: label,
      excludeSemantics: true,
      child: MediaQuery.disableAnimationsOf(context)
          ? text
          : AnimatedSwitcher(
              duration: AppMotion.change,
              reverseDuration: AppMotion.close,
              switchInCurve: AppMotion.enter,
              switchOutCurve: AppMotion.reverseExit,
              layoutBuilder: (current, previous) => Stack(
                alignment: Alignment.centerLeft,
                children: [...previous, ?current],
              ),
              transitionBuilder: (child, animation) => FadeTransition(
                opacity: animation,
                child: SlideTransition(
                  position: Tween<Offset>(
                    begin: const Offset(0, 0.15),
                    end: Offset.zero,
                  ).animate(animation),
                  child: child,
                ),
              ),
              child: text,
            ),
    );
  }
}
