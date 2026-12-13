import '../../core/budget_fill.dart';
import 'budget_pill_fill.dart';
import '../currency_scope.dart';

import 'package:material_ui/material_ui.dart';

import '../motion.dart';
import '../typography.dart';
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
    this.editing = false,
    this.labelOverride,
    this.budgetFill,
  });
  final String? labelOverride;
  final BudgetFillValues? budgetFill;
  final bool income;
  final bool editing;
  final int amount;
  final Color color;
  final double height;
  final VoidCallback? onTap;
  @override
  Widget build(BuildContext context) {
    final label = editing
        ? 'Cancel editing'
        : labelOverride ?? (income ? 'Overall balance' : 'Spent today');
    final centeredBudget = budgetFill != null && !income && !editing;
    return Semantics(
      label: editing
          ? label
          : '$label ${CurrencyScope.of(context).formatBalance(amount)}',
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
        child: Stack(
          fit: StackFit.expand,
          children: [
            if (budgetFill != null && !editing && !income)
              BudgetPillFill(values: budgetFill!),
            Material(
              type: MaterialType.transparency,
              child: InkWell(
                key: ValueKey(editing ? 'cancel-keypad-edit' : 'open-finance'),
                onTap: onTap,
                splashFactory: editing ? NoSplash.splashFactory : null,
                highlightColor: editing ? Colors.transparent : null,
                enableFeedback: !editing,
                borderRadius: BorderRadius.circular(40),
                child: Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 18),
                  child: editing
                      ? Row(
                          children: [
                            const Icon(Icons.close),
                            const SizedBox(width: 12),
                            Expanded(
                              child: Text(
                                label,
                                style: AppTypography.pillLabel,
                              ),
                            ),
                          ],
                        )
                      : VerticalModeTransition(
                          income: income,
                          clipBehavior: Clip.none,
                          fade: false,
                          travelFactor: 3,
                          revision: amount,
                          child: Row(
                            mainAxisAlignment: centeredBudget
                                ? MainAxisAlignment.center
                                : MainAxisAlignment.start,
                            children: [
                              Flexible(
                                fit: centeredBudget
                                    ? FlexFit.loose
                                    : FlexFit.tight,
                                child: Text(
                                  label,
                                  maxLines: 2,
                                  textAlign: centeredBudget
                                      ? TextAlign.center
                                      : TextAlign.start,
                                  textWidthBasis: centeredBudget
                                      ? TextWidthBasis.longestLine
                                      : TextWidthBasis.parent,
                                  style: AppTypography.pillLabel,
                                ),
                              ),
                              const SizedBox(width: 8),
                              Flexible(
                                fit: centeredBudget
                                    ? FlexFit.loose
                                    : FlexFit.tight,
                                child: FittedBox(
                                  alignment: centeredBudget
                                      ? Alignment.center
                                      : Alignment.centerRight,
                                  fit: BoxFit.scaleDown,
                                  child: RollingAmount(
                                    key: ValueKey(income),
                                    amount: amount,
                                  ),
                                ),
                              ),
                            ],
                          ),
                        ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
