import 'package:material_ui/material_ui.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../app/providers.dart';
import '../../../app/widgets/page_transition.dart';
import '../../../app/widgets/animated_money.dart';
import '../../../app/widgets/balance_motif.dart';
import '../../../core/money.dart';
import '../data/database.dart';
import '../data/ledger_repository.dart';
import '../domain/ledger.dart';
import 'entry_editor.dart';
import 'quick_expenses.dart';
import 'keypad_home.dart';
import 'settings_panel.dart';
import 'list_manager.dart';

final _destinations = ['Home', 'Activity', 'Wallets', 'Insights', 'Settings'];
final _icons = [
  Icons.space_dashboard_outlined,
  Icons.receipt_long_outlined,
  Icons.account_balance_wallet_outlined,
  Icons.bar_chart_rounded,
  Icons.tune_rounded,
];
final _months = [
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
  final _pager = PageController(initialPage: 1);
  final _searchController = TextEditingController();

  void _goToPage(int page) {
    setState(() => _page = page);
    final index = [1, 0, 3].indexOf(page);
    if (index >= 0 && _pager.hasClients) {
      if (MediaQuery.disableAnimationsOf(context)) {
        _pager.jumpToPage(index);
      } else {
        _pager.animateToPage(
          index,
          duration: const Duration(milliseconds: 220),
          curve: Curves.easeOutCubic,
        );
      }
    }
  }

  @override
  void dispose() {
    _pager.dispose();
    _searchController.dispose();
    super.dispose();
  }

  DateTime _month = DateTime(DateTime.now().year, DateTime.now().month);
  String _search = '';
  String? _filter;
  String? _walletFilter;

  @override
  Widget build(BuildContext context) {
    final ledger = ref.watch(ledgerProvider);
    final hintDismissed = ref.watch(
      preferencesProvider.select(
        (value) => value.asData?.value.navigationHintDismissed ?? true,
      ),
    );
    return LayoutBuilder(
      builder: (context, constraints) {
        final wide = constraints.maxWidth >= 900;
        final data = ledger.asData?.value;
        return CallbackShortcuts(
          bindings: {
            SingleActivator(LogicalKeyboardKey.keyN, control: true): () {
              if (data != null) {
                showEntryEditor(context, data);
              }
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
                            Center(child: CircularProgressIndicator()),
                        error: (error, stack) => Center(
                          child: Column(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Text('Could not open your local data.'),
                              SizedBox(height: 12),
                              FilledButton(
                                onPressed: () => ref.invalidate(ledgerProvider),
                                child: Text('Try again'),
                              ),
                            ],
                          ),
                        ),
                        data: (data) => wide
                            ? PageTransition(
                                page: _page,
                                child: _buildPage(data, true, _page),
                              )
                            : IndexedStack(
                                index: _page == 2
                                    ? 1
                                    : _page == 4
                                    ? 2
                                    : 0,
                                children: [
                                  PageView(
                                    controller: _pager,
                                    onPageChanged: (index) {
                                      if (_page != 2 && _page != 4) {
                                        setState(
                                          () => _page = [1, 0, 3][index],
                                        );
                                      }
                                    },
                                    children: [
                                      for (final page in [1, 0, 3])
                                        TickerMode(
                                          enabled: _page == page,
                                          child: _KeepPage(
                                            child: _mobilePage(data, page),
                                          ),
                                        ),
                                    ],
                                  ),
                                  TickerMode(
                                    enabled: _page == 2,
                                    child: _mobilePage(data, 2),
                                  ),
                                  TickerMode(
                                    enabled: _page == 4,
                                    child: _mobilePage(data, 4),
                                  ),
                                ],
                              ),
                      ),
                    ),
                  ),
                ],
              ),
              bottomNavigationBar: wide
                  ? null
                  : SafeArea(
                      top: false,
                      child: SizedBox(
                        height:
                            56 +
                            (hintDismissed
                                ? 0
                                : 48 *
                                      MediaQuery.textScalerOf(context)
                                          .scale(14) /
                                      14),
                        child: Column(
                          children: [
                            if (!hintDismissed)
                              SizedBox(
                                height:
                                    48 *
                                    MediaQuery.textScalerOf(context).scale(14) /
                                    14,
                                child: Row(
                                  children: [
                                    const SizedBox(width: 16),
                                    const Expanded(
                                      child: Text(
                                        'Swipe pages: Activity, Entry, Insights',
                                        style: TextStyle(fontSize: 12),
                                      ),
                                    ),
                                    IconButton(
                                      tooltip: 'Dismiss navigation hint',
                                      icon: const Icon(Icons.close, size: 18),
                                      onPressed: () async {
                                        try {
                                          await ref
                                              .read(
                                                preferencesRepositoryProvider,
                                              )
                                              .dismissNavigationHint();
                                        } catch (_) {
                                          if (context.mounted) {
                                            ScaffoldMessenger.of(context)
                                                .showSnackBar(
                                                  const SnackBar(
                                                    content: Text(
                                                      'Could not remember this setting. Try again.',
                                                    ),
                                                  ),
                                                );
                                          }
                                        }
                                      },
                                    ),
                                  ],
                                ),
                              ),
                            Row(
                              mainAxisAlignment: MainAxisAlignment.center,
                              spacing: 8,
                              children: [
                                for (final page in [1, 0, 3])
                                  Tooltip(
                                    message: page == 0
                                        ? 'Entry'
                                        : _destinations[page],
                                    child: Semantics(
                                      button: true,
                                      selected: _page == page,
                                      label: page == 0
                                          ? 'Entry'
                                          : _destinations[page],
                                      child: InkWell(
                                        onTap: () => _goToPage(page),
                                        child: SizedBox(
                                          width: 48,
                                          height: 48,
                                          child: Center(
                                            child: AnimatedContainer(
                                              duration:
                                                  MediaQuery.disableAnimationsOf(
                                                    context,
                                                  )
                                                  ? Duration.zero
                                                  : const Duration(
                                                      milliseconds: 140,
                                                    ),
                                              width: _page == page ? 22 : 6,
                                              height: 6,
                                              decoration: BoxDecoration(
                                                color: _page == page
                                                    ? Theme.of(context)
                                                          .colorScheme
                                                          .primary
                                                    : Theme.of(context)
                                                          .colorScheme
                                                          .outlineVariant,
                                                borderRadius:
                                                    BorderRadius.circular(8),
                                              ),
                                            ),
                                          ),
                                        ),
                                      ),
                                    ),
                                  ),
                              ],
                            ),
                          ],
                        ),
                      ),
                    ),
            ),
          ),
        );
      },
    );
  }

  Object? _mobilePageKey;
  List<Widget>? _mobilePageWidgets;

  Widget _mobilePage(LedgerSnapshot data, int page) {
    // Navigation changes ticker/viewport state, not the ledger or filter content.
    // Retain identical children so switching pages does not rebuild every page.
    final key = (
      data,
      Theme.of(context),
      _month,
      _search,
      _filter,
      _walletFilter,
    );
    if (_mobilePageKey != key) {
      _mobilePageKey = key;
      _mobilePageWidgets = [
        for (var page = 0; page < 5; page++) _buildPage(data, false, page),
      ];
    }
    return _mobilePageWidgets![page];
  }

  Widget _buildPage(LedgerSnapshot data, bool wide, int page) => page == 0
      ? Padding(
          padding: EdgeInsets.fromLTRB(16, 24, 16, 12),
          child: KeypadHome(data: data, menu: _moreMenu(data)),
        )
      : Center(
          child: ConstrainedBox(
            constraints: BoxConstraints(maxWidth: page == 0 ? 640 : 1280),
            child: ListView(
              padding: EdgeInsets.all(wide ? 40 : 20),
              children: [
                _header(wide, data, page: page),
                SizedBox(height: 16),
                if (page == 1) ..._history(data),
                if (page == 2) ...[
                  Text(
                    'Your money, in one place.',
                    style: TextStyle(
                      color: Theme.of(context).colorScheme.onSurfaceVariant,
                    ),
                  ),
                  SizedBox(height: 24),
                  FilledButton.icon(
                    onPressed: () => showListManager(context, wallets: true),
                    icon: Icon(Icons.edit_outlined),
                    label: Text('Edit wallet list'),
                  ),
                  SizedBox(height: 16),
                  _wallets(data),
                  SizedBox(height: 20),
                  _panel(
                    child: Text(
                      'Balances come from your transaction history. Record an income entry to add an existing balance. Transfers move money between wallets without counting as spending.',
                    ),
                  ),
                ],
                if (page == 3) ...[
                  _monthPicker(),
                  SizedBox(height: 24),
                  _summary(data, wide),
                  SizedBox(height: 24),
                  _spending(data),
                ],
                if (page == 4) _settings(),
                SizedBox(height: 32),
              ],
            ),
          ),
        );

  Widget _sidebar() => Material(
    color: Theme.of(context).colorScheme.surfaceContainerLow,
    child: Container(
      width: 224,
      height: double.infinity,
      padding: EdgeInsets.all(20),
      child: SingleChildScrollView(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            SizedBox(height: 24),
            Row(
              children: [
                CircleAvatar(
                  backgroundColor: Theme.of(context).colorScheme.secondary,
                  foregroundColor: Theme.of(context)
                      .colorScheme
                      .surfaceContainerLow,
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
            SizedBox(height: 12),
            Padding(
              padding: EdgeInsets.only(left: 4),
              child: Text(
                'A little clarity, every day.',
                style: TextStyle(
                  color: Theme.of(context).colorScheme.onSurfaceVariant,
                  fontSize: 12,
                ),
              ),
            ),
            SizedBox(height: 48),
            for (var i = 0; i < _destinations.length; i++)
              Padding(
                padding: EdgeInsets.only(bottom: 8),
                child: ListTile(
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(12),
                  ),
                  selected: _page == i,
                  selectedTileColor: Theme.of(context)
                      .colorScheme
                      .secondaryContainer,
                  selectedColor: Theme.of(context).colorScheme.secondary,
                  leading: Icon(_icons[i], size: 21),
                  title: Text(_destinations[i], style: TextStyle(fontSize: 14)),
                  onTap: () => _goToPage(i),
                ),
              ),
            SizedBox(height: 24),
            Container(
              padding: EdgeInsets.all(14),
              decoration: BoxDecoration(
                color: Theme.of(context).colorScheme.surface,
                borderRadius: BorderRadius.circular(14),
              ),
              child: Row(
                children: [
                  Icon(
                    Icons.phone_android_outlined,
                    size: 18,
                    color: Theme.of(context).colorScheme.onSurfaceVariant,
                  ),
                  SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      'On this device\nSaved locally',
                      style: TextStyle(
                        fontSize: 12,
                        color: Theme.of(context).colorScheme.onSurfaceVariant,
                      ),
                    ),
                  ),
                ],
              ),
            ),
            SizedBox(height: 12),
          ],
        ),
      ),
    ),
  );

  Widget _header(bool wide, LedgerSnapshot data, {int? page}) {
    final current = page ?? _page;
    return Row(
      children: [
        Expanded(
          child: Text(
            current == 0 ? 'money tracker' : _destinations[current],
            style: TextStyle(
              fontSize: current == 0 ? 18 : 26,
              fontWeight: FontWeight.w700,
              letterSpacing: -0.6,
            ),
          ),
        ),
        if (current != 0)
          IconButton.filled(
            tooltip: 'Add transaction',
            onPressed: () => showEntryEditor(context, data),
            icon: Icon(Icons.add),
            constraints: BoxConstraints(minWidth: 48, minHeight: 48),
          ),
        _moreMenu(data),
      ],
    );
  }

  Widget _moreMenu(LedgerSnapshot data) => PopupMenuButton<String>(
    tooltip: 'More',
    icon: Icon(Icons.more_horiz),
    onSelected: (value) async {
      if (value == 'sound') {
        try {
          final sound =
              ref.read(preferencesProvider).asData?.value.sound ?? true;
          await ref.read(preferencesRepositoryProvider).setSound(!sound);
        } catch (_) {
          if (mounted) {
            ScaffoldMessenger.of(context).showSnackBar(
              const SnackBar(
                content: Text('Could not change sound. Try again.'),
              ),
            );
          }
        }
      } else if (value == 'categories') {
        showListManager(context, wallets: false);
      } else if (value == 'presets') {
        showPresetManager(context, data);
      } else {
        _goToPage(int.parse(value));
      }
    },
    itemBuilder: (_) => [
      PopupMenuItem(
        value: 'sound',
        child: Text(
          (ref.read(preferencesProvider).asData?.value.sound ?? true)
              ? 'Mute sounds'
              : 'Enable sounds',
        ),
      ),
      PopupMenuItem(value: '2', child: Text('Wallets')),
      PopupMenuItem(value: 'categories', child: Text('Categories')),
      PopupMenuItem(value: 'presets', child: Text('Expense shortcuts')),
      PopupMenuItem(value: '4', child: Text('Settings')),
    ],
  );

  Widget _monthPicker() => Align(
    alignment: Alignment.centerLeft,
    child: DecoratedBox(
      decoration: ShapeDecoration(
        color: Theme.of(context).colorScheme.surfaceContainerLow,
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
            icon: Icon(Icons.chevron_left, size: 20),
          ),
          Flexible(
            child: Text(
              '${_months[_month.month - 1]} ${_month.year}',
              style: TextStyle(fontWeight: FontWeight.w600, fontSize: 13),
            ),
          ),
          IconButton(
            tooltip: 'Next month',
            onPressed: () => setState(
              () => _month = DateTime(_month.year, _month.month + 1),
            ),
            icon: Icon(Icons.chevron_right, size: 20),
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
      key: ValueKey('balance-panel'),
      width: double.infinity,
      padding: EdgeInsets.all(22),
      decoration: BoxDecoration(
        color: Theme.of(context).colorScheme.secondaryContainer,
        borderRadius: BorderRadius.circular(28),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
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
          SizedBox(height: 4),
          FittedBox(
            fit: BoxFit.scaleDown,
            alignment: Alignment.centerLeft,
            child: AnimatedMoney(
              amount: balance,
              style: TextStyle(
                fontSize: 48,
                height: 1.15,
                letterSpacing: -2,
                fontWeight: FontWeight.w800,
              ),
            ),
          ),
          SizedBox(height: 10),
          Text(
            'All wallets · all time',
            style: TextStyle(
              fontSize: 12,
              color: Theme.of(context).colorScheme.secondary,
            ),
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
            Theme.of(context).colorScheme.primaryContainer,
            Icons.south_west_rounded,
          ),
        ),
        SizedBox(width: 10),
        Expanded(
          child: _stat(
            'Expenses',
            expense,
            Theme.of(context).colorScheme.tertiaryContainer,
            Icons.north_east_rounded,
          ),
        ),
      ],
    );
    if (wide) {
      return Row(
        children: [
          Expanded(child: balanceTile),
          SizedBox(width: 16),
          Expanded(child: monthTiles),
        ],
      );
    }
    return Column(children: [balanceTile, SizedBox(height: 10), monthTiles]);
  }

  Widget _stat(String label, int amount, Color color, IconData icon) =>
      Container(
        padding: EdgeInsets.all(16),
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
                SizedBox(width: 6),
                Expanded(
                  child: Text(
                    label,
                    style: TextStyle(fontSize: 12, fontWeight: FontWeight.w600),
                  ),
                ),
              ],
            ),
            SizedBox(height: 10),
            FittedBox(
              fit: BoxFit.scaleDown,
              alignment: Alignment.centerLeft,
              child: AnimatedMoney(
                amount: amount,
                style: TextStyle(
                  fontSize: 26,
                  fontWeight: FontWeight.w700,
                  letterSpacing: -0.8,
                ),
              ),
            ),
            SizedBox(height: 4),
            Text(
              'Selected month',
              style: TextStyle(
                fontSize: 11,
                color: Theme.of(context).colorScheme.onSurfaceVariant,
              ),
            ),
          ],
        ),
      );

  Widget _wallets(LedgerSnapshot data) => LayoutBuilder(
    builder: (context, constraints) {
      final largeText = MediaQuery.textScalerOf(context).scale(14) > 20;
      final scroll = constraints.maxWidth < 340 || largeText;
      final cards = data.activeWallets.indexed.map((pair) {
        final (index, wallet) = pair;
        final tint = [
          Theme.of(context).colorScheme.secondaryContainer,
          Theme.of(context).colorScheme.primaryContainer,
          Theme.of(context).colorScheme.tertiaryContainer,
        ][index % 3];
        return Material(
          key: ValueKey('wallet-${wallet.id}'),
          color: Theme.of(context).colorScheme.surfaceContainerLow,
          borderRadius: BorderRadius.circular(22),
          clipBehavior: Clip.antiAlias,
          child: InkWell(
            onTap: () {
              _goToPage(1);
              setState(() {
                _walletFilter = wallet.id;
                _filter = null;
                _search = '';
                _searchController.clear();
              });
            },
            child: Padding(
              padding: EdgeInsets.all(14),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Container(
                        padding: EdgeInsets.all(5),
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
                      SizedBox(width: 6),
                      Expanded(
                        child: Text(
                          wallet.name,
                          style: TextStyle(
                            fontSize: 12,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                      ),
                    ],
                  ),
                  SizedBox(height: 10),
                  FittedBox(
                    fit: BoxFit.scaleDown,
                    alignment: Alignment.centerLeft,
                    child: Text(
                      Money.format(data.balance(wallet.id)),
                      style: TextStyle(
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
                      padding: EdgeInsets.only(right: 10),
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
                  if (i > 0) SizedBox(width: 10),
                  Expanded(child: cards[i]),
                ],
              ],
            );
    },
  );

  IconData _entryIcon(Entry entry, LedgerSnapshot data) {
    if (entry.kind == 'transfer') {
      return Icons.swap_horiz_rounded;
    }
    final items = data.items.where((item) => item.entryId == entry.id).toList();
    if (items.length > 1) {
      return Icons.receipt_long_rounded;
    }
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
        ? Theme.of(context).colorScheme.primaryContainer
        : isExpense
        ? Theme.of(context).colorScheme.tertiaryContainer
        : Theme.of(context).colorScheme.secondaryContainer;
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
            color: isExpense
                ? Theme.of(context).colorScheme.error
                : Theme.of(context).colorScheme.onSurface,
          ),
        );
        return ListTile(
          minTileHeight: 64,
          key: ValueKey(e.id),
          contentPadding: EdgeInsets.symmetric(vertical: 4),
          leading: Container(
            width: 44,
            height: 44,
            decoration: BoxDecoration(
              color: tint,
              borderRadius: BorderRadius.circular(isExpense ? 16 : 24),
            ),
            child: Icon(
              _entryIcon(e, data),
              size: 21,
              color: Theme.of(context).colorScheme.onSurface,
            ),
          ),
          title: Text(
            e.title,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: TextStyle(fontSize: 14, fontWeight: FontWeight.w600),
          ),
          subtitle: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                '$walletLabel · ${date.day} ${_months[date.month - 1].substring(0, 3)}${date.year == DateTime.now().year ? '' : ' ${date.year}'}',
                style: TextStyle(
                  fontSize: 11,
                  color: Theme.of(context).colorScheme.onSurfaceVariant,
                ),
              ),
              if (stacked)
                Padding(padding: EdgeInsets.only(top: 4), child: amountWidget),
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
      actionsOverflowButtonSpacing: 8,
      buttonPadding: const EdgeInsets.symmetric(horizontal: 4),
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
                style: TextStyle(fontSize: 30, fontWeight: FontWeight.w600),
              ),
              SizedBox(height: 12),
              Text('Type: ${e.kind}'),
              Text(
                'Wallet: ${data.wallets.firstWhere((w) => w.id == e.walletId).name}',
              ),
              if (e.destinationId != null)
                Text(
                  'To: ${data.wallets.firstWhere((w) => w.id == e.destinationId).name}',
                ),
              SizedBox(height: 16),
              for (final item in data.items.where((i) => i.entryId == e.id))
                Padding(
                  padding: EdgeInsets.only(bottom: 10),
                  child: Text(
                    '${item.name} · ${data.categories.where((c) => c.id == item.categoryId).firstOrNull?.name ?? 'No category'}\n${Money.format(item.amount)}',
                  ),
                ),
            ],
          ),
        ),
      ),
      actions: [
        TextButton(
          onPressed: () {
            Navigator.pop(dialogContext);
            showEntryEditor(context, data, entry: e);
          },
          child: Text('Edit'),
        ),
        TextButton(
          onPressed: () async {
            final confirmed = await showDialog<bool>(
              context: dialogContext,
              builder: (c) => AlertDialog(
                actionsOverflowButtonSpacing: 8,
                buttonPadding: const EdgeInsets.symmetric(horizontal: 4),
                title: Text('Delete transaction?'),
                content: Text(
                  'This removes it from your balances and spending totals.',
                ),
                actions: [
                  TextButton(
                    onPressed: () => Navigator.pop(c, false),
                    child: Text('Cancel'),
                  ),
                  FilledButton(
                    onPressed: () => Navigator.pop(c, true),
                    child: Text('Delete'),
                  ),
                ],
              ),
            );
            if (confirmed != true) {
              return;
            }
            try {
              await ref.read(ledgerRepositoryProvider).delete(e.id);
              if (dialogContext.mounted) {
                Navigator.pop(dialogContext);
              }
            } catch (_) {
              if (dialogContext.mounted) {
                ScaffoldMessenger.of(dialogContext).showSnackBar(
                  SnackBar(
                    content: Text('Could not delete. Please try again.'),
                  ),
                );
              }
            }
          },
          child: Text(
            'Delete',
            style: TextStyle(color: Theme.of(context).colorScheme.error),
          ),
        ),
        TextButton(
          onPressed: () => Navigator.pop(dialogContext),
          child: Text('Close'),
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
    final totals = <String?, int>{};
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
          Text(
            'Spending breakdown',
            style: TextStyle(fontSize: 17, fontWeight: FontWeight.w600),
          ),
          SizedBox(height: 6),
          Text(
            'By category · selected month',
            style: TextStyle(
              color: Theme.of(context).colorScheme.onSurfaceVariant,
              fontSize: 12,
            ),
          ),
          SizedBox(height: 24),
          if (total == 0)
            _empty(
              'A clearer picture, soon.',
              'Your expenses will show up by category.',
            ),
          if (total > 0) ...[
            Text(
              Money.format(total),
              style: TextStyle(
                fontSize: 28,
                fontWeight: FontWeight.w600,
                letterSpacing: -0.8,
              ),
            ),
            SizedBox(height: 24),
            for (final item in ranked)
              Padding(
                padding: EdgeInsets.only(bottom: 20),
                child: Column(
                  children: [
                    Row(
                      children: [
                        Expanded(
                          child: Text(
                            data.categories
                                    .where((c) => c.id == item.key)
                                    .firstOrNull
                                    ?.name ??
                                'No category',
                            style: TextStyle(fontSize: 12),
                          ),
                        ),
                        Text(
                          Money.format(item.value),
                          style: TextStyle(fontSize: 12),
                        ),
                      ],
                    ),
                    SizedBox(height: 8),
                    TweenAnimationBuilder<double>(
                      tween: Tween(begin: 0, end: item.value / total),
                      duration: MediaQuery.disableAnimationsOf(context)
                          ? Duration.zero
                          : Duration(milliseconds: 220),
                      builder: (context, value, child) => LinearProgressIndicator(
                        value: value,
                        semanticsLabel:
                            '${data.categories.where((c) => c.id == item.key).firstOrNull?.name ?? 'No category'}: ${Money.format(item.value)}',
                        minHeight: 8,
                        color: Theme.of(context).colorScheme.primary,
                        borderRadius: BorderRadius.circular(8),
                        backgroundColor: Theme.of(context)
                            .colorScheme
                            .tertiaryContainer,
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

  bool _matchesSearch(Entry entry, LedgerSnapshot data) {
    final date = DateTime.fromMillisecondsSinceEpoch(entry.occurredAt);
    final iso =
        '${date.year}-${date.month.toString().padLeft(2, '0')}-${date.day.toString().padLeft(2, '0')}';
    final walletNames = data.wallets
        .where((w) => w.id == entry.walletId || w.id == entry.destinationId)
        .map((w) => w.name)
        .join(' ');
    final amount =
        '${entry.amount ~/ 100}.${(entry.amount % 100).toString().padLeft(2, '0')}';
    final searchable =
        '${entry.title} $walletNames $amount ${Money.format(entry.amount)} $iso ${date.day}/${date.month}/${date.year} ${_months[date.month - 1]} ${entry.kind}'
            .toLowerCase();
    return _search
        .trim()
        .toLowerCase()
        .split(RegExp(r'\s+'))
        .every(searchable.contains);
  }

  void _clearFilters() => setState(() {
    _searchController.clear();
    _search = '';
    _filter = null;
    _walletFilter = null;
  });

  List<Widget> _history(LedgerSnapshot data) {
    final filtered = data.entries.where(
      (e) =>
          _matchesSearch(e, data) &&
          (_filter == null || e.kind == _filter) &&
          (_walletFilter == null ||
              e.walletId == _walletFilter ||
              e.destinationId == _walletFilter),
    );
    return [
      TextField(
        key: const ValueKey('history-search'),
        controller: _searchController,
        decoration: InputDecoration(
          hintText: 'Search title, amount, wallet or date',
          helperText: 'Dates: YYYY-MM-DD',
          prefixIcon: Icon(Icons.search),
        ),
        onChanged: (v) => setState(() => _search = v),
      ),
      SizedBox(height: 16),
      Wrap(
        spacing: 8,
        runSpacing: 8,
        children: [
          ChoiceChip(
            label: Text('All types'),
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
      SizedBox(height: 12),
      DropdownButtonFormField<String>(
        key: ValueKey('history-wallet-${_walletFilter ?? ''}'),
        initialValue: _walletFilter ?? '',
        decoration: InputDecoration(labelText: 'Wallet'),
        items: [
          DropdownMenuItem(value: '', child: Text('All wallets')),
          ...data.wallets.map(
            (w) => DropdownMenuItem(value: w.id, child: Text(w.name)),
          ),
        ],
        onChanged: (v) => setState(() => _walletFilter = v == '' ? null : v),
      ),
      if (_search.isNotEmpty || _filter != null || _walletFilter != null)
        TextButton.icon(
          onPressed: _clearFilters,
          icon: Icon(Icons.filter_alt_off_outlined),
          label: Text('Clear search and filters'),
        ),
      SizedBox(height: 20),
      _panel(
        child: Column(
          children: [
            if (data.entries.isEmpty)
              _empty(
                'No transactions yet.',
                'Go to Entry to record your first amount.',
              ),
            if (data.entries.isNotEmpty && filtered.isEmpty)
              _empty(
                'No matching transactions.',
                'Try another amount, wallet or date, or clear the filters.',
              ),
            ...filtered.map((e) => _entryRow(e, data)),
          ],
        ),
      ),
    ];
  }

  Widget _settings() => SettingsPanel();

  Widget _panel({required Widget child}) => Card(
    child: Padding(padding: EdgeInsets.all(20), child: child),
  );
  Widget _empty(String title, String body) => Padding(
    padding: EdgeInsets.symmetric(vertical: 24),
    child: Center(
      child: Column(
        children: [
          BalanceMotif(),
          SizedBox(height: 14),
          Text(title, style: TextStyle(fontWeight: FontWeight.w500)),
          SizedBox(height: 6),
          Text(
            body,
            textAlign: TextAlign.center,
            style: TextStyle(
              fontSize: 12,
              color: Theme.of(context).colorScheme.onSurfaceVariant,
            ),
          ),
        ],
      ),
    ),
  );
}

class _KeepPage extends StatefulWidget {
  const _KeepPage({required this.child});
  final Widget child;
  @override
  State<_KeepPage> createState() => _KeepPageState();
}

class _KeepPageState extends State<_KeepPage>
    with AutomaticKeepAliveClientMixin<_KeepPage> {
  @override
  bool get wantKeepAlive => true;
  @override
  Widget build(BuildContext context) {
    super.build(context);
    return widget.child;
  }
}
