import 'package:material_ui/material_ui.dart';

import '../../core/money.dart';
import '../motion.dart';

/// Only a mode change replays the reveal, never an entered digit or ledger total.
class ModeSummary extends StatefulWidget {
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
  State<ModeSummary> createState() => _ModeSummaryState();
}

class _ModeSummaryState extends State<ModeSummary>
    with SingleTickerProviderStateMixin {
  late final _controller = AnimationController(
    vsync: this,
    duration: AppMotion.change,
    value: 1,
  );
  late final _animation = CurvedAnimation(
    parent: _controller,
    curve: AppMotion.enter,
  );

  @override
  void didUpdateWidget(ModeSummary oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.income != oldWidget.income) {
      if (AppMotion.reduced(context)) {
        _controller.value = 1;
      } else {
        _controller.forward(from: 0);
      }
    }
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (AppMotion.reduced(context)) _controller.value = 1;
  }

  @override
  void dispose() {
    _animation.dispose();
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final label = widget.income ? 'Overall balance' : 'Spent today';
    return Semantics(
      label: '$label ${Money.format(widget.amount)}',
      excludeSemantics: true,
      child: AnimatedContainer(
        key: const ValueKey('summary-pill'),
        height: widget.height,
        duration: AppMotion.duration(context, AppMotion.change),
        curve: AppMotion.settle,
        padding: const EdgeInsets.symmetric(horizontal: 18),
        decoration: BoxDecoration(
          color: widget.color,
          borderRadius: BorderRadius.circular(40),
        ),
        child: FadeTransition(
          opacity: _animation,
          child: SlideTransition(
            position: Tween<Offset>(
              begin: const Offset(0, 0.08),
              end: Offset.zero,
            ).animate(_animation),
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
                    child: Text(
                      Money.format(widget.amount),
                      key: const ValueKey('summary-amount'),
                      style: const TextStyle(
                        fontSize: 26,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
