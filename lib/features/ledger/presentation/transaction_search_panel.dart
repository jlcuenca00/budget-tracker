import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';

import '../../../app/currency_scope.dart';
import '../../../app/motion.dart';
import '../data/database.dart';
import '../data/ledger_repository.dart';
import '../domain/transaction_search.dart';
import 'recent_transactions_list.dart';

class TransactionSearchPanel extends StatefulWidget {
  const TransactionSearchPanel({
    super.key,
    required this.data,
    required this.rowBuilder,
    required this.onBack,
    this.initialWallet,
  });
  final LedgerSnapshot data;
  final Widget Function(Entry) rowBuilder;
  final VoidCallback onBack;
  final String? initialWallet;
  @override
  State<TransactionSearchPanel> createState() => _TransactionSearchPanelState();
}

class _TransactionSearchPanelState extends State<TransactionSearchPanel> {
  final _search = TextEditingController();
  final _scroll = ScrollController(keepScrollOffset: false);
  String _query = '';
  String? _kind, _wallet;
  DateTimeRange? _range;
  LedgerSnapshot? _indexedData;
  String? _indexedCurrency;
  List<TransactionSearchDocument> _documents = [];
  @override
  void initState() {
    super.initState();
    _wallet = widget.initialWallet;
  }

  @override
  void didUpdateWidget(covariant TransactionSearchPanel oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.initialWallet != widget.initialWallet) {
      _wallet = widget.initialWallet;
      _kind = null;
      _range = null;
      _query = '';
      _search.clear();
    }
  }

  @override
  void dispose() {
    _search.dispose();
    _scroll.dispose();
    super.dispose();
  }

  void _change(VoidCallback action) {
    if (_scroll.hasClients) _scroll.jumpTo(0);
    setState(action);
  }

  Future<String?> _pick(
    String title,
    List<(String, String, IconData)> options,
    String? current,
  ) {
    FocusScope.of(context).unfocus();
    return showModalBottomSheet<String>(
      context: context,
      useSafeArea: true,
      showDragHandle: true,
      isScrollControlled: true,
      sheetAnimationStyle: AppMotion.overlay(context, sheet: true),
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(32)),
      ),
      builder: (context) => SizedBox(
        height: math.min(
          MediaQuery.sizeOf(context).height * .65,
          options.length * 64.0 + 80,
        ),
        child: Column(
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(24, 0, 12, 8),
              child: Row(
                children: [
                  Expanded(
                    child: Text(
                      title,
                      style: Theme.of(context).textTheme.titleLarge,
                    ),
                  ),
                  IconButton(
                    tooltip: 'Close filter',
                    onPressed: () => Navigator.pop(context),
                    icon: const Icon(Icons.close),
                  ),
                ],
              ),
            ),
            Expanded(
              child: ListView.builder(
                padding: const EdgeInsets.fromLTRB(12, 0, 12, 16),
                itemCount: options.length,
                itemBuilder: (context, i) {
                  final option = options[i];
                  final selected = option.$1 == (current ?? '');
                  return ListTile(
                    key: ValueKey(
                      'search-filter-${option.$1.isEmpty ? 'all' : option.$1}',
                    ),
                    minTileHeight: 60,
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(18),
                    ),
                    selected: selected,
                    selectedTileColor: Theme.of(context)
                        .colorScheme
                        .secondaryContainer,
                    leading: Icon(option.$3),
                    title: Text(option.$2),
                    trailing: selected ? const Icon(Icons.check_rounded) : null,
                    onTap: () => Navigator.pop(context, option.$1),
                  );
                },
              ),
            ),
          ],
        ),
      ),
    );
  }

  Future<void> _chooseKind() async {
    final value = await _pick('Transaction type', const [
      ('', 'All types', Icons.filter_alt_outlined),
      ('expense', 'Expense', Icons.remove_rounded),
      ('income', 'Income', Icons.add_rounded),
      ('transfer', 'Transfer', Icons.drag_handle_rounded),
    ], _kind);
    if (mounted && value != null) {
      _change(() => _kind = value.isEmpty ? null : value);
    }
  }

  Future<void> _chooseWallet() async {
    final value = await _pick('Wallet', [
      ('', 'All wallets', Icons.account_balance_wallet_outlined),
      for (final w in widget.data.wallets)
        (
          w.id,
          '${w.name}${w.archived == 1 ? ' · archived' : ''}',
          Icons.account_balance_wallet_outlined,
        ),
    ], _wallet);
    if (mounted && value != null) {
      _change(() => _wallet = value.isEmpty ? null : value);
    }
  }

  Future<void> _chooseDate() async {
    FocusScope.of(context).unfocus();
    final value = await showDateRangePicker(
      context: context,
      firstDate: DateTime(1900),
      lastDate: DateTime(2200),
      initialDateRange: _range,
      helpText: 'Filter transactions',
      saveText: 'Apply',
    );
    if (mounted && value != null) _change(() => _range = value);
  }

  void _index(String currency) {
    if (identical(_indexedData, widget.data) && _indexedCurrency == currency) {
      return;
    }
    _indexedData = widget.data;
    _indexedCurrency = currency;
    final wallets = {for (final w in widget.data.wallets) w.id: w.name};
    final categories = {for (final c in widget.data.categories) c.id: c.name};
    final details = <String, Set<String>>{};
    for (final item in widget.data.items) {
      (details[item.entryId] ??= {}).addAll([
        item.name,
        categories[item.categoryId] ?? '',
      ]);
    }
    const months = [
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
    _documents = [
      for (final e in widget.data.entries)
        (() {
          final date = DateTime.fromMillisecondsSinceEpoch(e.occurredAt);
          final iso =
              '${date.year}-${date.month.toString().padLeft(2, '0')}-${date.day.toString().padLeft(2, '0')}';
          final amount =
              '${e.amount ~/ 100}.${(e.amount % 100).toString().padLeft(2, '0')}';
          return TransactionSearchDocument(
            id: e.id,
            kind: e.kind,
            walletId: e.walletId,
            destinationId: e.destinationId,
            occurredAt: date,
            text:
                '${e.title} ${e.kind} ${wallets[e.walletId] ?? ''} ${wallets[e.destinationId] ?? ''} ${details[e.id]?.join(' ') ?? ''} '
                '$amount ${e.kind == 'expense'
                    ? '-'
                    : e.kind == 'income'
                    ? '+'
                    : ''}$amount '
                '${e.kind == 'expense'
                    ? '-'
                    : e.kind == 'income'
                    ? '+'
                    : ''}${CurrencyScope.of(context).format(e.amount)} $currency $iso '
                '${date.day}/${date.month}/${date.year} ${date.day} ${months[date.month - 1]} ${date.year}',
          );
        })(),
    ];
  }

  Widget _emptyState() => Center(
    child: SingleChildScrollView(
      padding: const EdgeInsets.all(24),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(
            widget.data.entries.isEmpty
                ? Icons.receipt_long_outlined
                : Icons.search_off_rounded,
            size: 36,
          ),
          const SizedBox(height: 12),
          Text(
            widget.data.entries.isEmpty
                ? 'No transactions yet'
                : 'No matching transactions',
            textAlign: TextAlign.center,
            style: Theme.of(context).textTheme.titleMedium,
          ),
          const SizedBox(height: 8),
          Text(
            widget.data.entries.isEmpty
                ? 'Saved entries will appear here.'
                : 'Try another search or clear a filter.',
            textAlign: TextAlign.center,
          ),
        ],
      ),
    ),
  );

  @override
  Widget build(BuildContext context) {
    final currency = CurrencyScope.of(context).code;
    _index(currency);
    final criteria = TransactionSearchCriteria(
      query: _query,
      kind: _kind,
      walletId: _wallet,
      start: _range?.start,
      end: _range?.end,
    );
    final ids = _documents.where(criteria.matches).map((d) => d.id).toSet();
    final rows = widget.data.entries.where((e) => ids.contains(e.id)).toList();
    final active =
        _query.isNotEmpty || _kind != null || _wallet != null || _range != null;
    final walletName =
        widget.data.wallets.where((w) => w.id == _wallet).firstOrNull?.name ??
        (_wallet == null ? 'All wallets' : 'Unavailable wallet');
    String day(DateTime value) =>
        '${value.day}/${value.month}/${value.year.toString().substring(2)}';
    return Center(
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 900),
        child: LayoutBuilder(
          builder: (context, viewport) => Column(
            key: const ValueKey('transaction-search-page'),
            children: [
              ConstrainedBox(
                constraints: BoxConstraints(
                  maxHeight: viewport.maxHeight * .64,
                ),
                child: SingleChildScrollView(
                  child: Column(
                    children: [
                      Padding(
                        padding: const EdgeInsets.fromLTRB(12, 12, 12, 4),
                        child: Row(
                          children: [
                            IconButton(
                              tooltip: 'Back',
                              onPressed: () {
                                FocusScope.of(context).unfocus();
                                widget.onBack();
                              },
                              icon: const Icon(Icons.arrow_back_rounded),
                            ),
                            Expanded(
                              child: Text(
                                'Search transactions',
                                style: Theme.of(context).textTheme.titleLarge
                                    ?.copyWith(fontWeight: FontWeight.w800),
                              ),
                            ),
                          ],
                        ),
                      ),
                      Padding(
                        padding: const EdgeInsets.fromLTRB(20, 8, 20, 8),
                        child: TextField(
                          key: const ValueKey('history-search'),
                          controller: _search,
                          autofocus: true,
                          textInputAction: TextInputAction.search,
                          decoration: InputDecoration(
                            hintText: 'Amount, note, wallet or category',
                            prefixIcon: const Icon(Icons.search_rounded),
                            suffixIcon: _query.isEmpty
                                ? null
                                : IconButton(
                                    tooltip: 'Clear search',
                                    icon: const Icon(Icons.close),
                                    onPressed: () => _change(() {
                                      _search.clear();
                                      _query = '';
                                    }),
                                  ),
                          ),
                          onChanged: (value) => _change(() => _query = value),
                          onSubmitted: (_) => FocusScope.of(context).unfocus(),
                        ),
                      ),
                      Padding(
                        padding: const EdgeInsets.symmetric(horizontal: 20),
                        child: Align(
                          alignment: Alignment.centerLeft,
                          child: Wrap(
                            spacing: 8,
                            runSpacing: 4,
                            children: [
                              InputChip(
                                key: const ValueKey('search-kind-filter'),
                                showCheckmark: false,
                                avatar: const Icon(
                                  Icons.filter_alt_outlined,
                                  size: 18,
                                ),
                                label: Text(
                                  _kind == null
                                      ? 'All types'
                                      : '${_kind![0].toUpperCase()}${_kind!.substring(1)}',
                                ),
                                selected: _kind != null,
                                onPressed: _chooseKind,
                                onDeleted: _kind == null
                                    ? null
                                    : () => _change(() => _kind = null),
                                deleteButtonTooltipMessage: 'Clear type filter',
                              ),
                              InputChip(
                                key: const ValueKey('search-wallet-filter'),
                                showCheckmark: false,
                                avatar: const Icon(
                                  Icons.account_balance_wallet_outlined,
                                  size: 18,
                                ),
                                label: Text(walletName),
                                selected: _wallet != null,
                                onPressed: _chooseWallet,
                                onDeleted: _wallet == null
                                    ? null
                                    : () => _change(() => _wallet = null),
                                deleteButtonTooltipMessage:
                                    'Clear wallet filter',
                              ),
                              InputChip(
                                key: const ValueKey('search-date-filter'),
                                showCheckmark: false,
                                avatar: const Icon(
                                  Icons.date_range_outlined,
                                  size: 18,
                                ),
                                label: Text(
                                  _range == null
                                      ? 'Any date'
                                      : '${day(_range!.start)} – ${day(_range!.end)}',
                                ),
                                selected: _range != null,
                                onPressed: _chooseDate,
                                onDeleted: _range == null
                                    ? null
                                    : () => _change(() => _range = null),
                                deleteButtonTooltipMessage: 'Clear date filter',
                              ),
                            ],
                          ),
                        ),
                      ),
                      Padding(
                        padding: const EdgeInsets.fromLTRB(24, 4, 12, 4),
                        child: Row(
                          children: [
                            Expanded(
                              child: Semantics(
                                liveRegion: true,
                                child: Text(
                                  '${rows.length} ${rows.length == 1 ? 'result' : 'results'}',
                                  style: Theme.of(context).textTheme.bodySmall,
                                ),
                              ),
                            ),
                            if (active)
                              TextButton(
                                onPressed: () => _change(() {
                                  _search.clear();
                                  _query = '';
                                  _kind = null;
                                  _wallet = null;
                                  _range = null;
                                }),
                                child: const Text('Clear all'),
                              ),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
              ),
              Expanded(
                child: NotificationListener<ScrollStartNotification>(
                  onNotification: (notice) {
                    if (notice.dragDetails != null) {
                      FocusScope.of(context).unfocus();
                    }
                    return false;
                  },
                  child: RecentTransactionsList(
                    key: ValueKey((
                      _query,
                      _kind,
                      _wallet,
                      _range?.start,
                      _range?.end,
                      currency,
                    )),
                    controller: _scroll,
                    reverse: false,
                    entries: rows,
                    activeIds: widget.data.entries.map((e) => e.id).toSet(),
                    rowBuilder: widget.rowBuilder,
                    emptyState: _emptyState(),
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
