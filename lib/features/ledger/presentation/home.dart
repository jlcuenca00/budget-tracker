import 'package:material_ui/material_ui.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../app/providers.dart';
import '../../../app/theme.dart';
import '../../../core/money.dart';
import '../data/database.dart';
import '../data/ledger_repository.dart';
import '../domain/ledger.dart';
import 'entry_editor.dart';

const _destinations = [
  'Overview',
  'Transactions',
  'Wallets',
  'Insights',
  'Settings',
];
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
                            constraints: const BoxConstraints(maxWidth: 1280),
                            child: ListView(
                              padding: EdgeInsets.all(wide ? 40 : 20),
                              children: [
                                _header(wide, data),
                                const SizedBox(height: 28),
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
                                const SizedBox(height: 96),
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
                      selectedIndex: _page,
                      onDestinationSelected: (v) => setState(() => _page = v),
                      destinations: List.generate(
                        _destinations.length,
                        (i) => NavigationDestination(
                          icon: Icon(_icons[i]),
                          label: _destinations[i],
                        ),
                      ),
                    ),
              floatingActionButton: wide || data == null
                  ? null
                  : FloatingActionButton(
                      tooltip: 'Add transaction',
                      onPressed: () => showEntryEditor(context, data),
                      child: const Icon(Icons.add),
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
      padding: const EdgeInsets.all(20),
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
                    style: TextStyle(fontWeight: FontWeight.w700, fontSize: 19),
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
          const Spacer(),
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
  );

  Widget _header(bool wide, LedgerSnapshot data) => Row(
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [
      Expanded(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text(
              'YOUR EVERYDAY FINANCES',
              style: TextStyle(
                letterSpacing: 1.8,
                fontSize: 10,
                fontWeight: FontWeight.w600,
                color: AppColors.muted,
              ),
            ),
            const SizedBox(height: 8),
            Text(
              _destinations[_page],
              style: const TextStyle(
                fontSize: 32,
                fontWeight: FontWeight.w600,
                letterSpacing: -1,
              ),
            ),
            if (_page == 0)
              const Padding(
                padding: EdgeInsets.only(top: 6),
                child: Text(
                  'Know where your money goes.',
                  style: TextStyle(color: AppColors.muted),
                ),
              ),
          ],
        ),
      ),
      if (wide)
        FilledButton.icon(
          onPressed: () => showEntryEditor(context, data),
          icon: const Icon(Icons.add, size: 18),
          label: const Text('Add transaction'),
        ),
    ],
  );

  List<Widget> _overview(LedgerSnapshot data, bool wide) => [
    _monthPicker(),
    const SizedBox(height: 20),
    _summary(data, wide),
    const SizedBox(height: 28),
    _section('Your wallets', action: () => setState(() => _page = 2)),
    const SizedBox(height: 14),
    _wallets(data),
    const SizedBox(height: 28),
    if (wide)
      Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Expanded(flex: 3, child: _recent(data)),
          const SizedBox(width: 24),
          Expanded(flex: 2, child: _spending(data)),
        ],
      )
    else ...[
      _recent(data),
      const SizedBox(height: 24),
      _spending(data),
    ],
  ];

  Widget _monthPicker() => Row(
    children: [
      IconButton(
        tooltip: 'Previous month',
        onPressed: () =>
            setState(() => _month = DateTime(_month.year, _month.month - 1)),
        icon: const Icon(Icons.chevron_left, size: 20),
      ),
      Text(
        '${_months[_month.month - 1]} ${_month.year}',
        style: const TextStyle(fontWeight: FontWeight.w600),
      ),
      IconButton(
        tooltip: 'Next month',
        onPressed: () =>
            setState(() => _month = DateTime(_month.year, _month.month + 1)),
        icon: const Icon(Icons.chevron_right, size: 20),
      ),
    ],
  );

  Widget _summary(LedgerSnapshot data, bool wide) {
    final income = data.total(EntryKind.income, _month);
    final expense = data.total(EntryKind.expense, _month);
    final balance = data.wallets.fold<int>(
      0,
      (sum, w) => sum + data.balance(w.id),
    );
    final tiles = [
      _stat(
        'Total balance',
        balance,
        'Across all wallets · all time',
        dark: true,
      ),
      _stat('Income', income, 'Selected month', icon: Icons.south_west_rounded),
      _stat(
        'Expenses',
        expense,
        'Selected month',
        icon: Icons.north_east_rounded,
      ),
    ];
    if (wide) {
      return Row(
        children: [
          for (var i = 0; i < tiles.length; i++) ...[
            if (i > 0) const SizedBox(width: 16),
            Expanded(child: tiles[i]),
          ],
        ],
      );
    }
    return Column(
      children: [
        tiles[0],
        const SizedBox(height: 12),
        Row(
          children: [
            Expanded(child: tiles[1]),
            const SizedBox(width: 12),
            Expanded(child: tiles[2]),
          ],
        ),
      ],
    );
  }

  Widget _stat(
    String label,
    int amount,
    String subtitle, {
    bool dark = false,
    IconData? icon,
  }) => Container(
    width: double.infinity,
    padding: const EdgeInsets.all(22),
    decoration: BoxDecoration(
      color: dark ? AppColors.green : Colors.white,
      borderRadius: BorderRadius.circular(20),
      border: dark ? null : Border.all(color: AppColors.border),
    ),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            Expanded(
              child: Text(
                label,
                style: TextStyle(
                  color: dark ? Colors.white70 : AppColors.muted,
                  fontSize: 13,
                ),
              ),
            ),
            Icon(
              icon ?? Icons.account_balance_wallet_outlined,
              size: 18,
              color: dark ? Colors.white70 : AppColors.muted,
            ),
          ],
        ),
        const SizedBox(height: 20),
        FittedBox(
          fit: BoxFit.scaleDown,
          child: Text(
            Money.format(amount),
            style: TextStyle(
              fontSize: 30,
              letterSpacing: -1,
              fontWeight: FontWeight.w600,
              color: dark ? Colors.white : AppColors.ink,
            ),
          ),
        ),
        const SizedBox(height: 8),
        Text(
          subtitle,
          style: TextStyle(
            color: dark ? Colors.white70 : AppColors.muted,
            fontSize: 11,
          ),
        ),
      ],
    ),
  );

  Widget _wallets(LedgerSnapshot data) => LayoutBuilder(
    builder: (context, constraints) {
      final narrow = constraints.maxWidth < 430;
      final cards = data.wallets
          .map(
            (w) => _panel(
              child: Row(
                children: [
                  CircleAvatar(
                    radius: 19,
                    backgroundColor: AppColors.pale,
                    foregroundColor: AppColors.green,
                    child: Icon(
                      w.id == 'cash'
                          ? Icons.payments_outlined
                          : Icons.account_balance_wallet_outlined,
                      size: 19,
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          w.name,
                          style: const TextStyle(
                            color: AppColors.muted,
                            fontSize: 12,
                          ),
                        ),
                        const SizedBox(height: 5),
                        FittedBox(
                          child: Text(
                            Money.format(data.balance(w.id)),
                            style: const TextStyle(
                              fontWeight: FontWeight.w600,
                              fontSize: 18,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          )
          .toList();
      return narrow
          ? SingleChildScrollView(
              scrollDirection: Axis.horizontal,
              child: Row(
                children: [
                  for (final card in cards)
                    Padding(
                      padding: const EdgeInsets.only(right: 12),
                      child: SizedBox(width: 220, child: card),
                    ),
                ],
              ),
            )
          : Row(
              children: [
                for (var i = 0; i < cards.length; i++) ...[
                  if (i > 0) const SizedBox(width: 12),
                  Expanded(child: cards[i]),
                ],
              ],
            );
    },
  );

  Widget _recent(LedgerSnapshot data) => _panel(
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        _section(
          'Recent transactions',
          action: () => setState(() => _page = 1),
        ),
        const SizedBox(height: 12),
        if (data.inMonth(_month).isEmpty)
          _empty(
            'Your story starts here.',
            'Add your first transaction to see it here.',
          ),
        ...data.inMonth(_month).take(5).map((e) => _entryRow(e, data)),
      ],
    ),
  );

  Widget _entryRow(Entry e, LedgerSnapshot data) {
    final date = DateTime.fromMillisecondsSinceEpoch(e.occurredAt);
    final wallet = data.wallets.firstWhere((w) => w.id == e.walletId).name;
    final isExpense = e.kind == 'expense';
    return ListTile(
      contentPadding: EdgeInsets.zero,
      leading: CircleAvatar(
        backgroundColor: AppColors.background,
        foregroundColor: AppColors.green,
        child: Icon(
          e.kind == 'transfer'
              ? Icons.swap_horiz
              : isExpense
              ? Icons.north_east
              : Icons.south_west,
          size: 18,
        ),
      ),
      title: Text(
        e.title,
        maxLines: 1,
        overflow: TextOverflow.ellipsis,
        style: const TextStyle(fontSize: 14, fontWeight: FontWeight.w500),
      ),
      subtitle: Text(
        '$wallet · ${date.day} ${_months[date.month - 1].substring(0, 3)}',
        style: const TextStyle(fontSize: 11, color: AppColors.muted),
      ),
      trailing: Text(
        '${isExpense
            ? '−'
            : e.kind == 'income'
            ? '+'
            : ''}${Money.format(e.amount)}',
        style: TextStyle(
          fontSize: 13,
          fontWeight: FontWeight.w600,
          color: isExpense ? AppColors.expense : AppColors.green,
        ),
      ),
      onTap: () => _entryDetails(e, data),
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
                    LinearProgressIndicator(
                      value: item.value / total,
                      minHeight: 6,
                      borderRadius: BorderRadius.circular(4),
                      backgroundColor: AppColors.pale,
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
          const Icon(Icons.spa_outlined, color: AppColors.muted, size: 28),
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
