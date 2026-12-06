import 'package:material_ui/material_ui.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../app/providers.dart';
import '../../../app/theme.dart';
import '../../../app/widgets/animated_money.dart';
import '../../../app/widgets/balance_motif.dart';
import '../../../core/money.dart';
import '../data/database.dart';
import '../data/ledger_repository.dart';
import '../domain/ledger.dart';
import 'entry_editor.dart';
import 'quick_expenses.dart';

const _destinations = ['Home', 'Activity', 'Wallets', 'Insights', 'Settings'];
const _icons = [
  Icons.space_dashboard_outlined,
  Icons.receipt_long_outlined,
  Icons.account_balance_wallet_outlined,
  Icons.bar_chart_rounded,
  Icons.tune_rounded,
];
const _months = [
  'January',
  'February',
  'March',
  'April',
  'May',
  'June',
  'July',
  'August',
  'September',
  'October',
  'November',
  'December',
];

class HomeScreen extends ConsumerStatefulWidget {
  const HomeScreen({super.key});
  @override
  ConsumerState<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends ConsumerState<HomeScreen> {
  int _page = 0;
  DateTime _month = DateTime(DateTime.now().year, DateTime.now().month);
  String _search = '';
  String? _filter;
  String? _walletFilter;

  @override
  Widget build(BuildContext context) {
    final ledger = ref.watch(ledgerProvider);
    return LayoutBuilder(
      builder: (context, constraints) {
        final wide = constraints.maxWidth >= 900;
        final data = ledger.asData?.value;
        return CallbackShortcuts(
          bindings: {
            const SingleActivator(LogicalKeyboardKey.keyN, control: true): () {
              if (data != null) showEntryEditor(context, data);
            },
          },
          child: Focus(
            autofocus: true,
            child: Scaffold(
              body: Row(
                children: [
                  if (wide) _sidebar(),
                  Expanded(
                    child: SafeArea(
                      child: ledger.when(
                        loading: () =>
                            const Center(child: CircularProgressIndicator()),
                        error: (error, stack) => Center(
                          child: Column(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              const Text('Could not open your local data.'),
                              const SizedBox(height: 12),
                              FilledButton(
                                onPressed: () => ref.invalidate(ledgerProvider),
                                child: const Text('Try again'),
                              ),
                            ],
                          ),
                        ),
                        data: (data) => Center(
                          child: ConstrainedBox(
                            constraints: BoxConstraints(
                              maxWidth: _page == 0 ? 640 : 1280,
                            ),
                            child: ListView(
                              padding: EdgeInsets.all(wide ? 40 : 20),
                              children: [
                                _header(wide, data),
                                const SizedBox(height: 16),
                                if (_page == 0) ..._overview(data, wide),
                                if (_page == 1) ..._history(data),
                                if (_page == 2) ...[
                                  const Text(
                                    'Your money, in one place.',
                                    style: TextStyle(color: AppColors.muted),
                                  ),
                                  const SizedBox(height: 24),
                                  _wallets(data),
                                  const SizedBox(height: 20),
                                  _panel(
                                    child: const Text(
                                      'Balances come from your transaction history. Record an income entry to add an existing balance. Transfers move money between wallets without counting as spending.',
                                    ),
                                  ),
                                ],
                                if (_page == 3) ...[
                                  _monthPicker(),
                                  const SizedBox(height: 24),
                                  _summary(data, wide),
                                  const SizedBox(height: 24),
                                  _spending(data),
                                ],
                                if (_page == 4) _settings(),
                                const SizedBox(height: 32),
                              ],
                            ),
                          ),
                        ),
                      ),
                    ),
                  ),
                ],
              ),
              bottomNavigationBar: wide
                  ? null
                  : NavigationBar(
                      animationDuration: MediaQuery.disableAnimationsOf(context)
                          ? Duration.zero
                          : const Duration(milliseconds: 180),
                      selectedIndex: _page == 1
                          ? 1
                          : _page == 3
                          ? 2
                          : 0,
                      onDestinationSelected: (v) =>
                          setState(() => _page = [0, 1, 3][v]),
                      destinations: [
                        for (final i in [0, 1, 3])
                          NavigationDestination(
                            icon: Icon(_icons[i]),
                            label: _destinations[i],
                          ),
                      ],
                    ),
            ),
          ),
        );
      },
    );
  }

  Widget _sidebar() => Material(
    color: Colors.white,
    child: Container(
      width: 224,
      height: double.infinity,
      padding: const EdgeInsets.all(20),
      child: SingleChildScrollView(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const SizedBox(height: 24),
            const Row(
              children: [
                CircleAvatar(
                  backgroundColor: AppColors.green,
                  foregroundColor: Colors.white,
                  child: Icon(Icons.spa_outlined),
                ),
                SizedBox(width: 10),
                Expanded(
                  child: FittedBox(
                    fit: BoxFit.scaleDown,
                    alignment: Alignment.centerLeft,
                    child: Text(
                      'money tracker',
                      style: TextStyle(
                        fontWeight: FontWeight.w700,
                        fontSize: 19,
                      ),
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 12),
            const Padding(
              padding: EdgeInsets.only(left: 4),
              child: Text(
                'A little clarity, every day.',
                style: TextStyle(color: AppColors.muted, fontSize: 12),
              ),
            ),
            const SizedBox(height: 48),
            for (var i = 0; i < _destinations.length; i++)
              Padding(
                padding: const EdgeInsets.only(bottom: 8),
                child: ListTile(
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(12),
                  ),
                  selected: _page == i,
                  selectedTileColor: AppColors.pale,
                  selectedColor: AppColors.green,
                  leading: Icon(_icons[i], size: 21),
                  title: Text(
                    _destinations[i],
                    style: const TextStyle(fontSize: 14),
                  ),
                  onTap: () => setState(() => _page = i),
                ),
              ),
            const SizedBox(height: 24),
            Container(
              padding: const EdgeInsets.all(14),
              decoration: BoxDecoration(
                color: AppColors.background,
                borderRadius: BorderRadius.circular(14),
              ),
              child: const Row(
                children: [
                  Icon(
                    Icons.phone_android_outlined,
                    size: 18,
                    color: AppColors.muted,
                  ),
                  SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      'On this device\nSaved locally',
                      style: TextStyle(fontSize: 12, color: AppColors.muted),
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 12),
          ],
        ),
      ),
    ),
  );

  Widget _header(bool wide, LedgerSnapshot data) => Row(
    children: [
      Expanded(
        child: Text(
          _page == 0 ? 'money tracker' : _destinations[_page],
          style: TextStyle(
            fontSize: _page == 0 ? 18 : 26,
            fontWeight: FontWeight.w700,
            letterSpacing: -0.6,
          ),
        ),
      ),
      if (_page != 0)
        IconButton.filled(
          tooltip: 'Add transaction',
          onPressed: () => showEntryEditor(context, data),
          icon: const Icon(Icons.add),
          constraints: const BoxConstraints(minWidth: 48, minHeight: 48),
        ),
      PopupMenuButton<String>(
        tooltip: 'More',
        icon: const Icon(Icons.more_horiz),
        onSelected: (value) {
          if (value == 'presets') {
            showPresetManager(context, data);
          } else {
            setState(() => _page = int.parse(value));
          }
        },
        itemBuilder: (_) => const [
          PopupMenuItem(value: '2', child: Text('Wallets')),
          PopupMenuItem(value: 'presets', child: Text('Expense shortcuts')),
          PopupMenuItem(value: '4', child: Text('Settings')),
        ],
      ),
    ],
  );

  List<Widget> _overview(LedgerSnapshot data, bool wide) {
    final today = DateTime.now();
    final start = DateTime(
      today.year,
      today.month,
      today.day,
    ).millisecondsSinceEpoch;
    final end = DateTime(
      today.year,
      today.month,
      today.day + 1,
    ).millisecondsSinceEpoch;
    final expenses = data.entries
        .where(
          (e) =>
              e.kind == 'expense' &&
              e.occurredAt >= start &&
              e.occurredAt < end,
        )
        .toList();
    final spent = expenses.fold<int>(0, (sum, e) => sum + e.amount);
    final balance = data.wallets.fold<int>(
      0,
      (sum, w) => sum + data.balance(w.id),
    );
    return [
      const SizedBox(height: 20),
      const Text(
        'Total balance',
        style: TextStyle(color: AppColors.muted, fontSize: 14),
      ),
      const SizedBox(height: 6),
      FittedBox(
        fit: BoxFit.scaleDown,
        alignment: Alignment.centerLeft,
        child: AnimatedMoney(
          amount: balance,
          style: const TextStyle(
            fontSize: 56,
            fontWeight: FontWeight.w800,
            letterSpacing: -2.5,
          ),
        ),
      ),
      Align(
        alignment: Alignment.centerLeft,
        child: TextButton.icon(
          key: const ValueKey('wallet-balances'),
          onPressed: () => _showWalletBalances(data),
          style: TextButton.styleFrom(
            foregroundColor: AppColors.muted,
            padding: EdgeInsets.zero,
          ),
          label: const Text('All wallets · all time'),
          icon: const Icon(Icons.expand_more, size: 18),
          iconAlignment: IconAlignment.end,
        ),
      ),
      Align(
        alignment: Alignment.centerLeft,
        child: Container(
          key: const ValueKey('today-spending'),
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
          decoration: const ShapeDecoration(
            color: AppColors.lavender,
            shape: StadiumBorder(),
          ),
          child: Text(
            '${Money.format(spent)} today · ${expenses.length} ${expenses.length == 1 ? 'expense' : 'expenses'}',
            style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w600),
          ),
        ),
      ),
      const SizedBox(height: 24),
      QuickExpenses(data: data),
      const SizedBox(height: 16),
      Tooltip(
        message: 'Add transaction',
        child: FilledButton.icon(
          onPressed: () => showEntryEditor(context, data),
          icon: const Icon(Icons.add),
          label: const Text('Add expense'),
        ),
      ),
      const SizedBox(height: 24),
      _section('Recent', action: () => setState(() => _page = 1)),
      if (data.entries.isEmpty)
        _empty(
          'No expenses yet.',
          'Use a shortcut or add your first transaction.',
        ),
      ...data.entries.take(3).map((e) => _entryRow(e, data)),
    ];
  }

  Future<void> _showWalletBalances(LedgerSnapshot data) =>
      showModalBottomSheet<void>(
        context: context,
        useSafeArea: true,
        isScrollControlled: true,
        builder: (sheetContext) => DraggableScrollableSheet(
          expand: false,
          initialChildSize: 0.45,
          minChildSize: 0.3,
          maxChildSize: 0.9,
          builder: (_, controller) => ListView(
            controller: controller,
            padding: const EdgeInsets.all(20),
            children: [
              Row(
                children: [
                  const Expanded(
                    child: Text(
                      'Wallet balances',
                      style: TextStyle(
                        fontSize: 22,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ),
                  IconButton(
                    tooltip: 'Close wallet balances',
                    onPressed: () => Navigator.pop(sheetContext),
                    icon: const Icon(Icons.close),
                  ),
                ],
              ),
              for (final wallet in data.wallets)
                ListTile(
                  key: ValueKey('wallet-${wallet.id}'),
                  title: Text(wallet.name),
                  trailing: Text(Money.format(data.balance(wallet.id))),
                  onTap: () {
                    Navigator.pop(sheetContext);
                    setState(() {
                      _page = 1;
                      _walletFilter = wallet.id;
                      _filter = null;
                      _search = '';
                    });
                  },
                ),
              TextButton(
                onPressed: () {
                  Navigator.pop(sheetContext);
                  setState(() => _page = 2);
                },
                child: const Text('View wallets'),
              ),
            ],
          ),
        ),
      );

  Widget _monthPicker() => Align(
    alignment: Alignment.centerLeft,
    child: DecoratedBox(
      decoration: const ShapeDecoration(
        color: Colors.white,
        shape: StadiumBorder(),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          IconButton(
            tooltip: 'Previous month',
            onPressed: () => setState(
              () => _month = DateTime(_month.year, _month.month - 1),
            ),
            icon: const Icon(Icons.chevron_left, size: 20),
          ),
          Flexible(
            child: Text(
              '${_months[_month.month - 1]} ${_month.year}',
              style: const TextStyle(fontWeight: FontWeight.w600, fontSize: 13),
            ),
          ),
          IconButton(
            tooltip: 'Next month',
            onPressed: () => setState(
              () => _month = DateTime(_month.year, _month.month + 1),
            ),
            icon: const Icon(Icons.chevron_right, size: 20),
          ),
        ],
      ),
    ),
  );

  Widget _summary(LedgerSnapshot data, bool wide) {
    final income = data.total(EntryKind.income, _month);
    final expense = data.total(EntryKind.expense, _month);
    final balance = data.wallets.fold<int>(
      0,
      (sum, w) => sum + data.balance(w.id),
    );
    final balanceTile = Container(
      key: const ValueKey('balance-panel'),
      width: double.infinity,
      padding: const EdgeInsets.all(22),
      decoration: BoxDecoration(
        color: AppColors.pale,
        borderRadius: BorderRadius.circular(28),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Row(
            children: [
              Expanded(
                child: Text(
                  'Total balance',
                  style: TextStyle(fontSize: 14, fontWeight: FontWeight.w600),
                ),
              ),
              BalanceMotif(),
            ],
          ),
          const SizedBox(height: 4),
          FittedBox(
            fit: BoxFit.scaleDown,
            alignment: Alignment.centerLeft,
            child: AnimatedMoney(
              amount: balance,
              style: const TextStyle(
                fontSize: 48,
                height: 1.15,
                letterSpacing: -2,
                fontWeight: FontWeight.w800,
              ),
            ),
          ),
          const SizedBox(height: 10),
          const Text(
            'All wallets · all time',
            style: TextStyle(fontSize: 12, color: AppColors.green),
          ),
        ],
      ),
    );
    final monthTiles = Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Expanded(
          child: _stat(
            'Income',
            income,
            AppColors.lavender,
            Icons.south_west_rounded,
          ),
        ),
        const SizedBox(width: 10),
        Expanded(
          child: _stat(
            'Expenses',
            expense,
            AppColors.peach,
            Icons.north_east_rounded,
          ),
        ),
      ],
    );
    if (wide) {
      return Row(
        children: [
          Expanded(child: balanceTile),
          const SizedBox(width: 16),
          Expanded(child: monthTiles),
        ],
      );
    }
    return Column(
      children: [balanceTile, const SizedBox(height: 10), monthTiles],
    );
  }

  Widget _stat(String label, int amount, Color color, IconData icon) =>
      Container(
        padding: const EdgeInsets.all(16),
        decoration: BoxDecoration(
          color: color,
          borderRadius: BorderRadius.circular(22),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Icon(icon, size: 17),
                const SizedBox(width: 6),
                Expanded(
                  child: Text(
                    label,
                    style: const TextStyle(
                      fontSize: 12,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 10),
            FittedBox(
              fit: BoxFit.scaleDown,
              alignment: Alignment.centerLeft,
              child: AnimatedMoney(
                amount: amount,
                style: const TextStyle(
                  fontSize: 26,
                  fontWeight: FontWeight.w700,
                  letterSpacing: -0.8,
                ),
              ),
            ),
            const SizedBox(height: 4),
            const Text(
              'Selected month',
              style: TextStyle(fontSize: 11, color: AppColors.muted),
            ),
          ],
        ),
      );

  Widget _wallets(LedgerSnapshot data) => LayoutBuilder(
    builder: (context, constraints) {
      final largeText = MediaQuery.textScalerOf(context).scale(14) > 20;
      final scroll = constraints.maxWidth < 340 || largeText;
      final cards = data.wallets.indexed.map((pair) {
        final (index, wallet) = pair;
        final tint = [
          AppColors.pale,
          AppColors.lavender,
          AppColors.peach,
        ][index % 3];
        return Material(
          key: ValueKey('wallet-${wallet.id}'),
          color: Colors.white,
          borderRadius: BorderRadius.circular(22),
          clipBehavior: Clip.antiAlias,
          child: InkWell(
            onTap: () => setState(() {
              _page = 1;
              _walletFilter = wallet.id;
              _filter = null;
              _search = '';
            }),
            child: Padding(
              padding: const EdgeInsets.all(14),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Container(
                        padding: const EdgeInsets.all(5),
                        decoration: BoxDecoration(
                          color: tint,
                          shape: BoxShape.circle,
                        ),
                        child: Icon(
                          wallet.id == 'cash'
                              ? Icons.payments_outlined
                              : Icons.account_balance_wallet_outlined,
                          size: 15,
                        ),
                      ),
                      const SizedBox(width: 6),
                      Expanded(
                        child: Text(
                          wallet.name,
                          style: const TextStyle(
                            fontSize: 12,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 10),
                  FittedBox(
                    fit: BoxFit.scaleDown,
                    alignment: Alignment.centerLeft,
                    child: Text(
                      Money.format(data.balance(wallet.id)),
                      style: const TextStyle(
                        fontWeight: FontWeight.w700,
                        fontSize: 17,
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
        );
      }).toList();
      return scroll
          ? SingleChildScrollView(
              scrollDirection: Axis.horizontal,
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  for (final card in cards)
                    Padding(
                      padding: const EdgeInsets.only(right: 10),
                      child: SizedBox(
                        width: largeText ? 190 : 150,
                        child: card,
                      ),
                    ),
                ],
              ),
            )
          : Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                for (var i = 0; i < cards.length; i++) ...[
                  if (i > 0) const SizedBox(width: 10),
                  Expanded(child: cards[i]),
                ],
              ],
            );
    },
  );

  IconData _entryIcon(Entry entry, LedgerSnapshot data) {
    if (entry.kind == 'transfer') return Icons.swap_horiz_rounded;
    final items = data.items.where((item) => item.entryId == entry.id).toList();
    if (items.length > 1) return Icons.receipt_long_rounded;
    final category = items.firstOrNull?.categoryId;
    return switch (category) {
      'food' => Icons.restaurant_rounded,
      'transport' => Icons.directions_bus_rounded,
      'shopping' => Icons.shopping_bag_outlined,
      'bills' => Icons.bolt_rounded,
      'salary' => Icons.work_outline_rounded,
      _ =>
        entry.kind == 'income'
            ? Icons.south_west_rounded
            : Icons.north_east_rounded,
    };
  }

  Widget _entryRow(Entry e, LedgerSnapshot data) {
    final date = DateTime.fromMillisecondsSinceEpoch(e.occurredAt);
    final wallet = data.wallets.firstWhere((w) => w.id == e.walletId).name;
    final destination = e.destinationId == null
        ? null
        : data.wallets.firstWhere((w) => w.id == e.destinationId).name;
    final walletLabel = destination == null ? wallet : '$wallet → $destination';
    final isExpense = e.kind == 'expense';
    final tint = e.kind == 'transfer'
        ? AppColors.lavender
        : isExpense
        ? AppColors.peach
        : AppColors.pale;
    final amount =
        '${isExpense
            ? '−'
            : e.kind == 'income'
            ? '+'
            : ''}${Money.format(e.amount)}';
    return LayoutBuilder(
      builder: (context, constraints) {
        final stacked =
            constraints.maxWidth < 340 ||
            MediaQuery.textScalerOf(context).scale(14) > 20 ||
            amount.length > 15;
        final amountWidget = Text(
          amount,
          style: TextStyle(
            fontSize: 14,
            fontWeight: FontWeight.w700,
            color: isExpense ? AppColors.expense : AppColors.ink,
          ),
        );
        return ListTile(
          key: ValueKey(e.id),
          contentPadding: const EdgeInsets.symmetric(vertical: 4),
          leading: Container(
            width: 44,
            height: 44,
            decoration: BoxDecoration(
              color: tint,
              borderRadius: BorderRadius.circular(isExpense ? 16 : 24),
            ),
            child: Icon(_entryIcon(e, data), size: 21, color: AppColors.ink),
          ),
          title: Text(
            e.title,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: const TextStyle(fontSize: 14, fontWeight: FontWeight.w600),
          ),
          subtitle: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                '$walletLabel · ${date.day} ${_months[date.month - 1].substring(0, 3)}',
                style: const TextStyle(fontSize: 11, color: AppColors.muted),
              ),
              if (stacked)
                Padding(
                  padding: const EdgeInsets.only(top: 4),
                  child: amountWidget,
                ),
            ],
          ),
          trailing: stacked ? null : amountWidget,
          onTap: () => _entryDetails(e, data),
        );
      },
    );
  }

  Future<void> _entryDetails(Entry e, LedgerSnapshot data) => showDialog<void>(
    context: context,
    builder: (dialogContext) => AlertDialog(
      title: Text(e.title),
      content: SizedBox(
        width: 380,
        child: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                Money.format(e.amount),
                style: const TextStyle(
                  fontSize: 30,
                  fontWeight: FontWeight.w600,
                ),
              ),
              const SizedBox(height: 12),
              Text('Type: ${e.kind}'),
              Text(
                'Wallet: ${data.wallets.firstWhere((w) => w.id == e.walletId).name}',
              ),
              if (e.destinationId != null)
                Text(
                  'To: ${data.wallets.firstWhere((w) => w.id == e.destinationId).name}',
                ),
              const SizedBox(height: 16),
              for (final item in data.items.where((i) => i.entryId == e.id))
                Padding(
                  padding: const EdgeInsets.only(bottom: 10),
                  child: Text(
                    '${item.name} · ${data.categories.firstWhere((c) => c.id == item.categoryId).name}\n${Money.format(item.amount)}',
                  ),
                ),
            ],
          ),
        ),
      ),
      actions: [
        TextButton(
          onPressed: () async {
            final confirmed = await showDialog<bool>(
              context: dialogContext,
              builder: (c) => AlertDialog(
                title: const Text('Delete transaction?'),
                content: const Text(
                  'This removes it from your balances and spending totals.',
                ),
                actions: [
                  TextButton(
                    onPressed: () => Navigator.pop(c, false),
                    child: const Text('Cancel'),
                  ),
                  FilledButton(
                    onPressed: () => Navigator.pop(c, true),
                    child: const Text('Delete'),
                  ),
                ],
              ),
            );
            if (confirmed != true) return;
            try {
              await ref.read(ledgerRepositoryProvider).delete(e.id);
              if (dialogContext.mounted) Navigator.pop(dialogContext);
            } catch (_) {
              if (dialogContext.mounted) {
                ScaffoldMessenger.of(dialogContext).showSnackBar(
                  const SnackBar(
                    content: Text('Could not delete. Please try again.'),
                  ),
                );
              }
            }
          },
          child: const Text(
            'Delete',
            style: TextStyle(color: AppColors.expense),
          ),
        ),
        TextButton(
          onPressed: () => Navigator.pop(dialogContext),
          child: const Text('Close'),
        ),
      ],
    ),
  );

  Widget _spending(LedgerSnapshot data) {
    final ids = data
        .inMonth(_month)
        .where((e) => e.kind == 'expense')
        .map((e) => e.id)
        .toSet();
    final totals = <String, int>{};
    for (final item in data.items.where((i) => ids.contains(i.entryId))) {
      totals.update(
        item.categoryId,
        (v) => v + item.amount,
        ifAbsent: () => item.amount,
      );
    }
    final ranked = totals.entries.toList()
      ..sort((a, b) => b.value.compareTo(a.value));
    final total = totals.values.fold<int>(0, (sum, amount) => sum + amount);
    return _panel(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Text(
            'Spending breakdown',
            style: TextStyle(fontSize: 17, fontWeight: FontWeight.w600),
          ),
          const SizedBox(height: 6),
          const Text(
            'By category · selected month',
            style: TextStyle(color: AppColors.muted, fontSize: 12),
          ),
          const SizedBox(height: 24),
          if (total == 0)
            _empty(
              'A clearer picture, soon.',
              'Your expenses will show up by category.',
            ),
          if (total > 0) ...[
            Text(
              Money.format(total),
              style: const TextStyle(
                fontSize: 28,
                fontWeight: FontWeight.w600,
                letterSpacing: -0.8,
              ),
            ),
            const SizedBox(height: 24),
            for (final item in ranked)
              Padding(
                padding: const EdgeInsets.only(bottom: 20),
                child: Column(
                  children: [
                    Row(
                      children: [
                        Expanded(
                          child: Text(
                            data.categories
                                .firstWhere((c) => c.id == item.key)
                                .name,
                            style: const TextStyle(fontSize: 12),
                          ),
                        ),
                        Text(
                          Money.format(item.value),
                          style: const TextStyle(fontSize: 12),
                        ),
                      ],
                    ),
                    const SizedBox(height: 8),
                    TweenAnimationBuilder<double>(
                      tween: Tween(begin: 0, end: item.value / total),
                      duration: MediaQuery.disableAnimationsOf(context)
                          ? Duration.zero
                          : const Duration(milliseconds: 280),
                      builder: (context, value, child) => LinearProgressIndicator(
                        value: value,
                        semanticsLabel:
                            '${data.categories.firstWhere((c) => c.id == item.key).name}: ${Money.format(item.value)}',
                        minHeight: 8,
                        color: AppColors.primary,
                        borderRadius: BorderRadius.circular(8),
                        backgroundColor: AppColors.peach,
                      ),
                    ),
                  ],
                ),
              ),
          ],
        ],
      ),
    );
  }

  List<Widget> _history(LedgerSnapshot data) {
    final filtered = data.entries.where(
      (e) =>
          e.title.toLowerCase().contains(_search.toLowerCase()) &&
          (_filter == null || e.kind == _filter) &&
          (_walletFilter == null ||
              e.walletId == _walletFilter ||
              e.destinationId == _walletFilter),
    );
    return [
      TextField(
        decoration: const InputDecoration(
          hintText: 'Search transactions',
          prefixIcon: Icon(Icons.search),
        ),
        onChanged: (v) => setState(() => _search = v),
      ),
      const SizedBox(height: 16),
      Wrap(
        spacing: 8,
        runSpacing: 8,
        children: [
          ChoiceChip(
            label: const Text('All types'),
            selected: _filter == null,
            onSelected: (_) => setState(() => _filter = null),
          ),
          for (final kind in EntryKind.values)
            ChoiceChip(
              label: Text(kind.name),
              selected: _filter == kind.name,
              onSelected: (_) => setState(() => _filter = kind.name),
            ),
        ],
      ),
      const SizedBox(height: 12),
      DropdownButtonFormField<String>(
        initialValue: _walletFilter ?? '',
        decoration: const InputDecoration(labelText: 'Wallet'),
        items: [
          const DropdownMenuItem(value: '', child: Text('All wallets')),
          ...data.wallets.map(
            (w) => DropdownMenuItem(value: w.id, child: Text(w.name)),
          ),
        ],
        onChanged: (v) => setState(() => _walletFilter = v == '' ? null : v),
      ),
      const SizedBox(height: 20),
      _panel(
        child: Column(
          children: [
            if (filtered.isEmpty)
              _empty(
                'No transactions found.',
                'Try another search or add a transaction.',
              ),
            ...filtered.map((e) => _entryRow(e, data)),
          ],
        ),
      ),
    ];
  }

  Widget _settings() => _panel(
    child: const Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          'Private by default',
          style: TextStyle(fontSize: 20, fontWeight: FontWeight.w600),
        ),
        SizedBox(height: 12),
        Text(
          'Your transactions are saved on this device. No account is required.',
        ),
        Divider(height: 40),
        ListTile(
          contentPadding: EdgeInsets.zero,
          leading: Icon(Icons.currency_exchange),
          title: Text('Currency'),
          subtitle: Text('Philippine peso (PHP)'),
        ),
        ListTile(
          contentPadding: EdgeInsets.zero,
          leading: Icon(Icons.devices_outlined),
          title: Text('Device sync'),
          subtitle: Text('Planned · pairing and local Wi-Fi sync'),
        ),
        ListTile(
          contentPadding: EdgeInsets.zero,
          leading: Icon(Icons.backup_outlined),
          title: Text('Backups & export'),
          subtitle: Text('Planned · local backups and CSV export'),
        ),
        ListTile(
          contentPadding: EdgeInsets.zero,
          leading: Icon(Icons.flag_outlined),
          title: Text('Budgets'),
          subtitle: Text('Planned · optional monthly limits'),
        ),
      ],
    ),
  );

  Widget _section(String title, {VoidCallback? action}) => Row(
    children: [
      Expanded(
        child: Text(
          title,
          style: const TextStyle(fontSize: 17, fontWeight: FontWeight.w600),
        ),
      ),
      if (action != null)
        TextButton(
          onPressed: action,
          child: const Text('View all', style: TextStyle(fontSize: 12)),
        ),
    ],
  );
  Widget _panel({required Widget child}) => Card(
    child: Padding(padding: const EdgeInsets.all(20), child: child),
  );
  Widget _empty(String title, String body) => Padding(
    padding: const EdgeInsets.symmetric(vertical: 24),
    child: Center(
      child: Column(
        children: [
          const BalanceMotif(),
          const SizedBox(height: 14),
          Text(title, style: const TextStyle(fontWeight: FontWeight.w500)),
          const SizedBox(height: 6),
          Text(
            body,
            textAlign: TextAlign.center,
            style: const TextStyle(fontSize: 12, color: AppColors.muted),
          ),
        ],
      ),
    ),
  );
}
