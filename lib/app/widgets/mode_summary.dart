import 'package:material_ui/material_ui.dart';

import '../../core/money.dart';
import '../motion.dart';
import 'vertical_mode_transition.dart';
import 'rolling_amount.dart';

/// Only a mode change replays the reveal, never an entered digit or ledger total.
class ModeSummary extends StatelessWidget {
  const ModeSummary({
    super.key,
    required this.income,
    required this.amount,
    required this.color,
    required this.height,
    this.onTap,
  });
  final bool income;
  final int amount;
  final Color color;
  final double height;
  final VoidCallback? onTap;
  @override
  Widget build(BuildContext context) {
    final label = income ? 'Overall balance' : 'Spent today';
    return Semantics(
      label: '$label ${Money.format(amount)}',
      button: onTap != null,
      onTap: onTap,
      excludeSemantics: true,
      child: AnimatedContainer(
        key: const ValueKey('summary-pill'),
        clipBehavior: Clip.antiAlias,
        height: height,
        duration: AppMotion.duration(context, AppMotion.change),
        curve: AppMotion.settle,
        decoration: BoxDecoration(
          color: color,
          borderRadius: BorderRadius.circular(40),
        ),
        child: Material(
          type: MaterialType.transparency,
          child: InkWell(
            key: const ValueKey('open-finance'),
            onTap: onTap,
            borderRadius: BorderRadius.circular(40),
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 18),
              child: VerticalModeTransition(
                income: income,
                clipBehavior: Clip.none,
                fade: false,
                travelFactor: 3,
                revision: amount,
                child: Row(
                  children: [
                    Expanded(
                      child: Text(
                        label,
                        maxLines: 2,
                        style: const TextStyle(
                          fontFamily: 'Manrope',
                          fontSize: 18,
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: FittedBox(
                        alignment: Alignment.centerRight,
                        fit: BoxFit.scaleDown,
                        child: RollingAmount(
                          key: ValueKey(income),
                          amount: amount,
                          travelDistance: height,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
