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
  });
  final bool income;
  final int amount;
  final Color color;
  final double height;
  @override
  Widget build(BuildContext context) {
    final label = income ? 'Overall balance' : 'Spent today';
    return Semantics(
      label: '$label ${Money.format(amount)}',
      excludeSemantics: true,
      child: AnimatedContainer(
        key: const ValueKey('summary-pill'),
        clipBehavior: Clip.antiAlias,
        height: height,
        duration: AppMotion.duration(context, AppMotion.change),
        curve: AppMotion.settle,
        padding: const EdgeInsets.symmetric(horizontal: 18),
        decoration: BoxDecoration(
          color: color,
          borderRadius: BorderRadius.circular(40),
        ),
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
                    fontSize: 18,
                    fontWeight: FontWeight.w700,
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
    );
  }
}
