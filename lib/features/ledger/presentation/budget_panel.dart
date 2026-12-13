import 'package:material_ui/material_ui.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:uuid/uuid.dart';

import '../../../app/currency_scope.dart';
import '../../../app/providers.dart';
import '../../../app/widgets/stats_sheet.dart';
import '../../../core/money.dart';
import '../domain/budget.dart';

String _date(BuildContext context, int day) =>
    MaterialLocalizations.of(context).formatMediumDate(budgetDate(day));

Future<void> showBudgetPanel(BuildContext context) => showStatsSheet(
  context,
  name: 'budget',
  builder: (_, controller) => BudgetPanel(controller: controller),
);

class BudgetShortcut extends ConsumerWidget {
  const BudgetShortcut({super.key});
  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final book = ref.watch(budgetProvider);
    final plan = book.asData?.value.current;
    return ListTile(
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
      trailing: const Icon(Icons.expand_more),
      onTap: () => showBudgetPanel(context),
    );
  }
}

class BudgetPanel extends ConsumerWidget {
  const BudgetPanel({super.key, this.controller});
  final ScrollController? controller;
  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final book = ref.watch(budgetProvider);
    final ledger = ref.watch(ledgerProvider);
    final now = ref.watch(budgetClockProvider).asData?.value ?? DateTime.now();
    final currency = CurrencyScope.of(context);
    return ListView(
      controller: controller,
      padding: const EdgeInsets.fromLTRB(24, 0, 24, 32),
      children: [
        Text('Budget', style: Theme.of(context).textTheme.headlineSmall),
        const SizedBox(height: 8),
        const Text(
          'A spending plan across all wallets. Income and transfers do not use this budget.',
        ),
        const SizedBox(height: 24),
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
        ] else if (!book.hasValue || !ledger.hasValue)
          const Center(child: CircularProgressIndicator())
        else ...[
          if (book.requireValue.current case final plan?) ...[
            Builder(
              builder: (context) {
                final progress = BudgetProgress.calculate(
                  plan,
                  ledger.requireValue.entries.map(
                    (e) => BudgetExpense(
                      e.kind,
                      e.amount,
                      budgetDay(
                        DateTime.fromMillisecondsSinceEpoch(e.occurredAt),
                      ),
                    ),
                  ),
                  now,
                );
                return Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Text(
                      progress.completed
                          ? 'Period complete'
                          : progress.upcoming
                          ? 'Starts ${_date(context, plan.start)}'
                          : '${progress.daysLeft} days left · including today',
                      style: Theme.of(context).textTheme.titleMedium,
                    ),
                    const SizedBox(height: 8),
                    Text(
                      currency.formatBalance(progress.remaining),
                      style: Theme.of(context).textTheme.headlineLarge,
                    ),
                    Text(
                      progress.remaining < 0
                          ? 'Over the period budget'
                          : 'Remaining from ${currency.formatBalance(plan.amount)}',
                    ),
                    const SizedBox(height: 16),
                    LinearProgressIndicator(
                      value: (progress.spent / plan.amount).clamp(0.0, 1.0),
                      minHeight: 8,
                      borderRadius: BorderRadius.circular(4),
                    ),
                    const SizedBox(height: 16),
                    Text(
                      '${_date(context, plan.start)} – ${_date(context, plan.end)}',
                    ),
                    const SizedBox(height: 16),
                    _figure('Spent', currency.formatBalance(progress.spent)),
                    if (!progress.completed) ...[
                      _figure(
                        progress.upcoming
                            ? 'Starting daily allowance'
                            : 'Today’s allowance',
                        currency.formatBalance(progress.allowance),
                      ),
                      if (progress.active)
                        _figure(
                          'Left today',
                          currency.formatBalance(progress.todayRemaining),
                        ),
                    ] else
                      Text(
                        progress.remaining >= 0
                            ? 'You finished with ${currency.formatBalance(progress.remaining)} unspent.'
                            : 'You spent ${currency.formatBalance(-progress.remaining)} beyond the plan.',
                      ),
                    const SizedBox(height: 12),
                    Text(
                      plan.rollover == BudgetRollover.spread
                          ? 'Unused money is spread across remaining days.'
                          : 'Unused allowance carries into today. Overspending reduces future allowances.',
                    ),
                    const SizedBox(height: 12),
                    if (!progress.completed)
                      OutlinedButton(
                        onPressed: () => _edit(context, plan),
                        child: const Text('Edit budget'),
                      ),
                    if (progress.completed)
                      FilledButton(
                        onPressed: () => _edit(context, null),
                        child: const Text('Start next budget'),
                      ),
                    TextButton(
                      onPressed: () async {
                        try {
                          await ref
                              .read(budgetRepositoryProvider)
                              .archive(plan.id);
                        } catch (_) {
                          if (context.mounted)
                            ScaffoldMessenger.of(context).showSnackBar(
                              const SnackBar(
                                content: Text(
                                  'Could not stop budget. Try again.',
                                ),
                              ),
                            );
                        }
                      },
                      child: const Text('Stop tracking · keep history'),
                    ),
                  ],
                );
              },
            ),
          ] else ...[
            const Text(
              'Choose how much you want to spend and when. Existing expenses in that date range will count automatically.',
            ),
            const SizedBox(height: 16),
            FilledButton(
              key: const ValueKey('create-budget'),
              onPressed: () => _edit(context, null),
              child: const Text('Set a budget'),
            ),
          ],
          if (book.requireValue.plans.any((p) => p.archived)) ...[
            const SizedBox(height: 24),
            Text(
              'Past budgets',
              style: Theme.of(context).textTheme.titleMedium,
            ),
            const Text(
              'Recalculated from current transactions, including later edits.',
            ),
            for (final plan in book.requireValue.plans.reversed.where(
              (p) => p.archived,
            ))
              Builder(
                builder: (context) {
                  final progress = BudgetProgress.calculate(
                    plan,
                    ledger.requireValue.entries.map(
                      (e) => BudgetExpense(
                        e.kind,
                        e.amount,
                        budgetDay(
                          DateTime.fromMillisecondsSinceEpoch(e.occurredAt),
                        ),
                      ),
                    ),
                    now,
                  );
                  return Padding(
                    padding: const EdgeInsets.symmetric(vertical: 16),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          '${_date(context, plan.start)} – ${_date(context, plan.end)}',
                          style: const TextStyle(fontWeight: FontWeight.w700),
                        ),
                        const SizedBox(height: 6),
                        Text(
                          'Spent ${currency.formatBalance(progress.spent)} of ${currency.formatBalance(plan.amount)}',
                        ),
                        Text(
                          'Remaining ${currency.formatBalance(progress.remaining)}',
                        ),
                      ],
                    ),
                  );
                },
              ),
          ],
        ],
      ],
    );
  }

  Widget _figure(String label, String value) => Padding(
    padding: const EdgeInsets.symmetric(vertical: 8),
    child: Wrap(
      alignment: WrapAlignment.spaceBetween,
      spacing: 16,
      runSpacing: 4,
      children: [
        Text(label),
        Text(value, style: const TextStyle(fontWeight: FontWeight.w700)),
      ],
    ),
  );
  Future<void> _edit(BuildContext context, BudgetPlan? plan) => showStatsSheet(
    context,
    name: 'budget-editor',
    builder: (_, controller) =>
        BudgetEditor(plan: plan, controller: controller),
  );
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
  bool _saving = false;
  String? _error;
  @override
  void dispose() {
    _amount.dispose();
    super.dispose();
  }

  Future<void> _dates() async {
    FocusScope.of(context).unfocus();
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
    if (mounted && range != null)
      setState(() {
        _start = budgetDay(range.start);
        _end = budgetDay(range.end);
      });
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
      if (mounted)
        setState(
          () => _error =
              'Could not save budget. Your inputs are still here. Try again.',
        );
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
        padding: EdgeInsets.fromLTRB(
          24,
          0,
          24,
          MediaQuery.viewInsetsOf(context).bottom + 32,
        ),
        children: [
          Text(
            widget.plan == null ? 'Set a budget' : 'Edit budget',
            textAlign: TextAlign.center,
            style: Theme.of(context).textTheme.titleLarge,
          ),
          const SizedBox(height: 36),
          Text(
            'Total budget',
            textAlign: TextAlign.center,
            style: Theme.of(context).textTheme.titleSmall?.copyWith(
              color: Theme.of(context).colorScheme.onSurfaceVariant,
            ),
          ),
          Padding(
            padding: const EdgeInsets.symmetric(vertical: 24),
            child: Semantics(
              label: 'Total budget',
              child: TextField(
                key: const ValueKey('budget-amount'),
                controller: _amount,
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
                  hintText: '0',
                  hintStyle: Theme.of(context).textTheme.displayLarge?.copyWith(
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
                onChanged: (_) => setState(() {}),
              ),
            ),
          ),
          const SizedBox(height: 28),
          ListTile(
            key: const ValueKey('budget-date-range'),
            minTileHeight: 64,
            contentPadding: const EdgeInsets.symmetric(horizontal: 8),
            leading: const Icon(Icons.calendar_month_outlined),
            title: Text('${_date(context, _start)} – ${_date(context, _end)}'),
            subtitle: Text('$days days · including both dates'),
            trailing: const Icon(Icons.expand_more),
            onTap: _saving ? null : _dates,
          ),
          const SizedBox(height: 28),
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
          FilledButton(
            key: const ValueKey('save-budget'),
            onPressed: _saving ? null : _save,
            style: FilledButton.styleFrom(
              minimumSize: const Size.fromHeight(60),
            ),
            child: Text(_saving ? 'Saving…' : 'Apply budget'),
          ),
        ],
      ),
    );
  }
}
