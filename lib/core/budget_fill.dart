/// Presentation ratios only; financial amounts remain integer minor units.
class BudgetFillValues {
  const BudgetFillValues(this.saved, this.preview);
  factory BudgetFillValues.forAmounts({
    required int allowance,
    required int remaining,
    required int draft,
  }) {
    double ratio(int amount) =>
        allowance <= 0 ? 0 : (amount / allowance).clamp(0.0, 1.0);
    return BudgetFillValues(ratio(remaining), ratio(remaining - draft));
  }
  final double saved, preview;
  bool get hasDraft => (saved - preview).abs() > .000001;
}
