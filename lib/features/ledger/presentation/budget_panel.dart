import '../../onboarding/onboarding.dart';
import '../../../app/widgets/budget_pill_fill.dart';
import '../../../core/budget_fill.dart';

import 'package:material_ui/material_ui.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:uuid/uuid.dart';

import '../../../app/currency_scope.dart';
import '../../../app/providers.dart';
import '../../../app/motion.dart';
import '../../../core/money.dart';
import '../domain/budget.dart';

String _date(BuildContext context, int day) =>
    MaterialLocalizations.of(context).formatMediumDate(budgetDate(day));

/// Content-sized budget routes, capped for scrolling instead of padded tall.
Future<void> _showBudgetSheet(
  BuildContext context, {
  required String name,
  required WidgetBuilder builder,
}) => showModalBottomSheet<void>(
  context: context,
  routeSettings: RouteSettings(name: name),
  isScrollControlled: true,
  useSafeArea: true,
  showDragHandle: true,
  isDismissible: true,
  enableDrag: true,
  barrierColor: Colors.black.withValues(alpha: .42),
  sheetAnimationStyle: AppMotion.overlay(context, sheet: true),
  shape: const RoundedRectangleBorder(
    borderRadius: BorderRadius.vertical(top: Radius.circular(32)),
  ),
  clipBehavior: Clip.antiAlias,
  builder: (context) => LayoutBuilder(
    builder: (context, constraints) {
      final keyboard = MediaQuery.viewInsetsOf(context).bottom;
      final maximum = (constraints.maxHeight - keyboard)
          .clamp(0.0, constraints.maxHeight * .72)
          .toDouble();
      return Padding(
        padding: EdgeInsets.only(bottom: keyboard),
        child: ConstrainedBox(
          constraints: BoxConstraints(maxHeight: maximum),
          child: builder(context),
        ),
      );
    },
  ),
);

Future<void> showBudgetPanel(BuildContext context, {VoidCallback? onBack}) =>
    _showBudgetSheet(
      context,
      name: 'budget',
      builder: (_) => WalkthroughTarget(
        id: 'practice-budget',
        child: BudgetPanel(onBack: onBack),
      ),
    );

class BudgetShortcut extends ConsumerWidget {
  const BudgetShortcut({super.key});
  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final book = ref.watch(budgetProvider);
    final plan = book.asData?.value.current;
    return WalkthroughTarget(
      id: 'open-budget',
      child: ListTile(
        key: const ValueKey('open-budget'),
        leading: const Icon(Icons.savings_outlined),
        title: const Text('Budget'),
        subtitle: Text(
          book.hasError
              ? 'Could not load budget'
              : plan == null
              ? 'Set an amount and a date range'
              : '${_date(context, plan.start)} – ${_date(context, plan.end)}',
        ),
        onTap: () => showBudgetPanel(context),
      ),
    );
  }
}

class BudgetPanel extends ConsumerWidget {
  const BudgetPanel({super.key, this.controller, this.onBack});
  final VoidCallback? onBack;
  final ScrollController? controller;
  Future<void> _edit(
    BuildContext context,
    WidgetRef ref,
    BudgetPlan? plan,
  ) async {
    await _showBudgetSheet(
      context,
      name: 'budget-editor',
      builder: (_) => BudgetEditor(plan: plan),
    );
    if (!context.mounted) return;
    final guide = ref.read(walkthroughProvider);
    if (guide.practice && plan == null && guide.step == 6) {
      Navigator.of(context).pop(); // Practice continues on the real dashboard.
    }
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final book = ref.watch(budgetProvider);
    final ledger = ref.watch(ledgerProvider);
    final now = ref.watch(budgetClockProvider).asData?.value ?? DateTime.now();
    final ready =
        book.hasValue && !book.hasError && ledger.hasValue && !ledger.hasError;
    final plan = book.asData?.value.current;
    BudgetProgress status(BudgetPlan p) => BudgetProgress.calculate(
      p,
      ledger.requireValue.entries.map(
        (e) => BudgetExpense(
          e.kind,
          e.amount,
          budgetDay(DateTime.fromMillisecondsSinceEpoch(e.occurredAt)),
        ),
      ),
      now,
    );
    final current = ready && plan != null ? status(plan) : null;
    return ListView(
      key: const ValueKey('budget-overview'),
      controller: controller,
      shrinkWrap: true,
      padding: const EdgeInsets.fromLTRB(20, 0, 20, 20),
      children: [
        Row(
          children: [
            IconButton(
              key: const ValueKey('budget-back'),
              tooltip: 'Back to Your money',
              icon: const Icon(Icons.arrow_back_rounded),
              onPressed: () {
                Navigator.of(context).pop();
                onBack?.call();
              },
            ),
            Expanded(
              child: Text(
                'Budget',
                textAlign: TextAlign.center,
                style: Theme.of(context).textTheme.titleLarge,
              ),
            ),
            IconButton(
              key: const ValueKey('edit-budget'),
              tooltip: plan == null ? 'Set a budget' : 'Edit budget',
              onPressed: ready ? () => _edit(context, ref, plan) : null,
              icon: const Icon(Icons.edit_outlined),
            ),
          ],
        ),
        const SizedBox(height: 12),
        if (book.hasError || ledger.hasError) ...[
          const Text(
            'Could not load your budget. Your records have not been changed.',
          ),
          TextButton(
            onPressed: () {
              ref.invalidate(budgetProvider);
              ref.invalidate(ledgerProvider);
            },
            child: const Text('Retry'),
          ),
        ] else if (!ready)
          const Padding(
            padding: EdgeInsets.all(24),
            child: Center(child: CircularProgressIndicator()),
          )
        else ...[
          if (plan != null) ...[
            BudgetOverview(progress: current!),
            if (current.completed) ...[
              const SizedBox(height: 12),
              FilledButton(
                onPressed: () => _edit(context, ref, null),
                child: const Text('Start next budget'),
              ),
            ],
            WalkthroughTarget(
              id: 'end-budget',
              child: TextButton(
                key: const ValueKey('end-budget'),
                onPressed: () async {
                  try {
                    await ref.read(budgetRepositoryProvider).archive(plan.id);
                    if (context.mounted &&
                        ref.read(walkthroughProvider).practice) {
                      Navigator.of(context).pop();
                    }
                  } catch (_) {
                    if (context.mounted) {
                      ScaffoldMessenger.of(context).showSnackBar(
                        const SnackBar(
                          content: Text('Could not stop budget. Try again.'),
                        ),
                      );
                    }
                  }
                },
                child: const Text('End budget'),
              ),
            ),
          ] else ...[
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 20),
              child: Column(
                children: [
                  const Text(
                    'No budget yet',
                    style: TextStyle(fontSize: 22, fontWeight: FontWeight.w700),
                  ),
                  const SizedBox(height: 8),
                  const Text(
                    'Choose an amount and dates. Existing expenses in that period count automatically.',
                    textAlign: TextAlign.center,
                  ),
                  const SizedBox(height: 20),
                  WalkthroughTarget(
                    id: 'create-budget',
                    child: FilledButton(
                      key: const ValueKey('create-budget'),
                      onPressed: () => _edit(context, ref, null),
                      child: const Text('Set a budget'),
                    ),
                  ),
                ],
              ),
            ),
          ],
        ],
      ],
    );
  }
}

/// Reference hierarchy, own colors/shapes: spent hero + period and days tiles.
class BudgetOverview extends StatelessWidget {
  const BudgetOverview({super.key, required this.progress});
  final BudgetProgress progress;
  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    final currency = CurrencyScope.of(context);
    final p = progress;
    Widget tile(Widget child, String id) => Container(
      key: ValueKey(id),
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(
        color: colors.surfaceContainerLow,
        borderRadius: BorderRadius.circular(22),
      ),
      child: child,
    );
    final period = tile(
      Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            currency.formatBalance(p.plan.amount),
            style: Theme.of(context).textTheme.headlineSmall,
          ),
          const Text('Starting budget'),
          const SizedBox(height: 16),
          Text(
            '${_date(context, p.plan.start)} – ${_date(context, p.plan.end)}',
            style: Theme.of(context).textTheme.bodySmall,
          ),
        ],
      ),
      'budget-starting-card',
    );
    final days = tile(
      Column(
        crossAxisAlignment: CrossAxisAlignment.center,
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Text(
            '${p.upcoming ? p.plan.start - p.today : p.daysLeft}',
            style: Theme.of(context).textTheme.headlineLarge,
          ),
          Text(
            p.upcoming ? 'Days until start' : 'Days left',
            textAlign: TextAlign.center,
          ),
        ],
      ),
      'budget-days-card',
    );
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Container(
          key: const ValueKey('budget-spent-card'),
          clipBehavior: Clip.antiAlias,
          decoration: BoxDecoration(
            color: colors.primaryContainer,
            borderRadius: BorderRadius.circular(26),
          ),
          child: Stack(
            children: [
              Positioned.fill(
                child: BudgetPillFill(
                  key: const ValueKey('budget-main-fill'),
                  values: BudgetFillValues.forAmounts(
                    allowance: p.plan.amount,
                    remaining: p.remaining,
                    draft: 0,
                  ),
                ),
              ),
              Padding(
                padding: const EdgeInsets.all(22),
                child: DefaultTextStyle.merge(
                  style: TextStyle(color: colors.onPrimaryContainer),
                  textAlign: TextAlign.center,
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      if (p.completed || p.upcoming) ...[
                        Text(
                          p.completed ? 'Period complete' : 'Upcoming budget',
                        ),
                        const SizedBox(height: 12),
                      ],
                      Text(
                        currency.formatBalance(p.spent),
                        key: const ValueKey('budget-spent-amount'),
                        textAlign: TextAlign.center,
                        style: Theme.of(context).textTheme.headlineLarge
                            ?.copyWith(color: colors.onPrimaryContainer),
                      ),
                      const Text(
                        'Spent',
                        key: ValueKey('budget-spent-label'),
                        textAlign: TextAlign.center,
                      ),
                      const SizedBox(height: 20),
                      Wrap(
                        alignment: WrapAlignment.center,
                        spacing: 20,
                        runSpacing: 6,
                        children: [
                          Text(
                            '${(p.spent / p.plan.amount * 100).toStringAsFixed(0)}% of budget',
                          ),
                          Text('${currency.formatBalance(p.remaining)} left'),
                        ],
                      ),
                    ],
                  ),
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: 12),
        LayoutBuilder(
          builder: (context, constraints) {
            if (constraints.maxWidth < 300 ||
                MediaQuery.textScalerOf(context).scale(16) > 22) {
              return Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [period, const SizedBox(height: 12), days],
              );
            }
            return IntrinsicHeight(
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Expanded(flex: 3, child: period),
                  const SizedBox(width: 12),
                  Expanded(flex: 2, child: days),
                ],
              ),
            );
          },
        ),
      ],
    );
  }
}

class BudgetEditor extends ConsumerStatefulWidget {
  const BudgetEditor({super.key, this.plan, this.controller});
  final BudgetPlan? plan;
  final ScrollController? controller;
  @override
  ConsumerState<BudgetEditor> createState() => _BudgetEditorState();
}

class _BudgetEditorState extends ConsumerState<BudgetEditor> {
  late final _amount = TextEditingController(
    text: widget.plan == null
        ? ''
        : Money.formatBalance(
            widget.plan!.amount,
            symbol: '',
          ).replaceAll(',', ''),
  );
  late int _start = widget.plan?.start ?? budgetDay(DateTime.now());
  late int _end = widget.plan?.end ?? _start + 6;
  late final String _id = widget.plan?.id ?? const Uuid().v4();
  final _amountFocus = FocusNode();
  bool _saving = false;
  String? _error;
  void _focusChanged() {
    if (mounted) setState(() {});
  }

  @override
  void initState() {
    super.initState();
    _amountFocus.addListener(_focusChanged);
  }

  @override
  void dispose() {
    _amountFocus.removeListener(_focusChanged);
    _amountFocus.dispose();
    _amount.dispose();
    super.dispose();
  }

  Future<void> _dates() async {
    FocusScope.of(context).unfocus();
    ref.read(walkthroughProvider).act('budget-picker-opened');
    final range = await showDateRangePicker(
      context: context,
      firstDate: DateTime(2000),
      lastDate: DateTime(2200, 12, 31),
      initialDateRange: DateTimeRange(
        start: budgetDate(_start),
        end: budgetDate(_end),
      ),
      helpText: 'Budget dates · both days included',
    );
    if (mounted) ref.read(walkthroughProvider).act('budget-picker-closed');
    if (mounted && range != null) {
      ref.read(walkthroughProvider).act('budget-dates-reviewed');
      setState(() {
        _start = budgetDay(range.start);
        _end = budgetDay(range.end);
      });
    }
  }

  Future<void> _save() async {
    if (_saving) return;
    setState(() {
      _saving = true;
      _error = null;
    });
    try {
      final plan = BudgetPlan(
        id: _id,
        amount: Money.parse(_amount.text),
        start: _start,
        end: _end,
        rollover: BudgetRollover.spread,
      );
      await ref
          .read(budgetRepositoryProvider)
          .save(plan, create: widget.plan == null);
      if (mounted) Navigator.pop(context);
    } on FormatException catch (error) {
      if (mounted) setState(() => _error = error.message.toString());
    } catch (_) {
      if (mounted) {
        setState(
          () => _error =
              'Could not save budget. Your inputs are still here. Try again.',
        );
      }
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final days = _end - _start + 1;
    int? amount;
    try {
      amount = Money.parse(_amount.text);
    } catch (_) {}
    return PopScope(
      canPop: !_saving,
      child: ListView(
        controller: widget.controller,
        shrinkWrap: true,
        padding: const EdgeInsets.fromLTRB(24, 0, 24, 20),
        children: [
          Row(
            children: [
              IconButton(
                key: const ValueKey('budget-editor-back'),
                tooltip: 'Back to budget',
                onPressed: _saving ? null : () => Navigator.maybePop(context),
                icon: const Icon(Icons.arrow_back_rounded),
              ),
              Expanded(
                child: Text(
                  widget.plan == null ? 'Set a budget' : 'Edit budget',
                  textAlign: TextAlign.center,
                  style: Theme.of(context).textTheme.titleLarge,
                ),
              ),
              const SizedBox(width: 48),
            ],
          ),
          const SizedBox(height: 20),
          Text(
            'Total budget',
            textAlign: TextAlign.center,
            style: Theme.of(context).textTheme.titleSmall?.copyWith(
              color: Theme.of(context).colorScheme.onSurfaceVariant,
            ),
          ),
          Padding(
            padding: const EdgeInsets.symmetric(vertical: 16),
            child: Semantics(
              label: 'Total budget',
              child: WalkthroughTarget(
                id: 'budget-amount',
                child: TextField(
                  key: const ValueKey('budget-amount'),
                  controller: _amount,
                  focusNode: _amountFocus,
                  enabled: !_saving,
                  textAlign: TextAlign.center,
                  style: Theme.of(context).textTheme.displayLarge,
                  keyboardType: const TextInputType.numberWithOptions(
                    decimal: true,
                  ),
                  textInputAction: TextInputAction.done,
                  onSubmitted: (_) => FocusScope.of(context).unfocus(),
                  inputFormatters: [
                    FilteringTextInputFormatter.allow(RegExp(r'[0-9.]')),
                  ],
                  decoration: InputDecoration(
                    filled: false,
                    hintText: _amountFocus.hasFocus ? null : '0',
                    hintStyle: Theme.of(context).textTheme.displayLarge
                        ?.copyWith(
                          color: Theme.of(context).colorScheme.onSurfaceVariant,
                        ),
                    border: InputBorder.none,
                    enabledBorder: InputBorder.none,
                    focusedBorder: InputBorder.none,
                    disabledBorder: InputBorder.none,
                    contentPadding: const EdgeInsets.symmetric(
                      horizontal: 8,
                      vertical: 12,
                    ),
                  ),
                  onChanged: (_) {
                    setState(() {});
                    var valid = false;
                    try {
                      valid = Money.parse(_amount.text) > 0;
                    } catch (_) {}
                    ref
                        .read(walkthroughProvider)
                        .act(
                          valid
                              ? 'budget-amount-valid'
                              : 'budget-amount-invalid',
                        );
                  },
                ),
              ),
            ),
          ),
          const SizedBox(height: 20),
          WalkthroughTarget(
            id: 'budget-date-range',
            child: ListTile(
              key: const ValueKey('budget-date-range'),
              minTileHeight: 64,
              contentPadding: const EdgeInsets.symmetric(horizontal: 8),
              leading: const Icon(Icons.calendar_month_outlined),
              title: Text(
                '${_date(context, _start)} – ${_date(context, _end)}',
              ),
              subtitle: Text('$days days · including both dates'),
              trailing: const Icon(Icons.expand_more),
              onTap: _saving ? null : _dates,
            ),
          ),
          const SizedBox(height: 20),
          const Divider(height: 1),
          const SizedBox(height: 20),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 8),
            child: Wrap(
              alignment: WrapAlignment.spaceBetween,
              crossAxisAlignment: WrapCrossAlignment.center,
              spacing: 16,
              runSpacing: 8,
              children: [
                Text('Per day', style: Theme.of(context).textTheme.titleMedium),
                Text(
                  amount == null || days <= 0
                      ? '—'
                      : CurrencyScope.of(context).formatBalance(amount ~/ days),
                  key: const ValueKey('budget-per-day'),
                  style: Theme.of(context).textTheme.headlineSmall,
                ),
              ],
            ),
          ),
          if (_error != null)
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 16),
              child: Text(
                _error!,
                style: TextStyle(color: Theme.of(context).colorScheme.error),
              ),
            ),
          const SizedBox(height: 20),
          WalkthroughTarget(
            id: 'save-budget',
            child: FilledButton(
              key: const ValueKey('save-budget'),
              onPressed: _saving ? null : _save,
              style: FilledButton.styleFrom(
                minimumSize: const Size.fromHeight(60),
              ),
              child: Text(_saving ? 'Saving…' : 'Apply budget'),
            ),
          ),
        ],
      ),
    );
  }
}
