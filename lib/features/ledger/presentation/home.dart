import 'dart:developer' as developer;

import 'package:material_ui/material_ui.dart';

import '../../../app/motion.dart';

import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../app/providers.dart';
import '../../../app/widgets/page_transition.dart';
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
import 'insights_panel.dart';
import 'transaction_row.dart';
import 'transaction_swipe.dart';
import '../../../app/widgets/top_panel.dart';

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
  final _searchController = TextEditingController();
  final _recentController = ScrollController();
  void _resetRecent() {
    if (_recentController.hasClients) _recentController.jumpTo(0);
  }

  void _goToPage(int page) {
    setState(() => _page = page);
  }

  @override
  void dispose() {
    _searchController.dispose();
    _recentController.dispose();
    super.dispose();
  }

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
            SingleActivator(LogicalKeyboardKey.keyN, control: true): () {
              if (data != null) {
                showEntryEditor(context, data);
              }
            },
          },
          child: Focus(
            autofocus: true,
            child: PopScope(
              canPop: _page == 0,
              onPopInvokedWithResult: (didPop, _) {
                if (!didPop && _page != 0) _goToPage(0);
              },
              child: Scaffold(
                body: Row(
                  children: [
                    if (wide) _sidebar(),
                    Expanded(
                      child: SafeArea(
                        top: wide || _page != 0,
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
                                  onPressed: () =>
                                      ref.invalidate(ledgerProvider),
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
                              : PageTransition(
                                  page: _page,
                                  fade: false,
                                  child: IndexedStack(
                                    index: _page,
                                    children: [
                                      for (var page = 0; page < 5; page++)
                                        TickerMode(
                                          enabled: _page == page,
                                          child: _mobilePage(data, page),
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
            ),
          ),
        );
      },
    );
  }

  final _mobilePageKeys = List<Object?>.filled(5, null);
  final _mobilePageWidgets = List<Widget>.filled(5, const SizedBox.shrink());

  Widget _mobilePage(LedgerSnapshot data, int page) {
    // IndexedStack still builds its offstage children. Keep those exact widget
    // instances until visited; refresh the selected page with the latest data.
    if (page != _page) return _mobilePageWidgets[page];
    final key = (data, Theme.of(context), _search, _filter, _walletFilter);
    if (_mobilePageKeys[page] != key) {
      _mobilePageKeys[page] = key;
      _mobilePageWidgets[page] = developer.Timeline.timeSync(
        'Ledger.buildSelectedPage',
        () => _buildPage(data, false, page),
        arguments: {'page': page, 'entries': data.entries.length},
      );
    }
    return _mobilePageWidgets[page];
  }

  Widget _recentPanel(LedgerSnapshot data) => Column(
    children: [
      Padding(
        padding: const EdgeInsets.symmetric(horizontal: 20),
        child: Row(
          children: [
            const Expanded(
              child: Text(
                'Recent transactions',
                style: TextStyle(fontSize: 18, fontWeight: FontWeight.w700),
              ),
            ),
            _settingsButton(data),
          ],
        ),
      ),
      const Padding(
        padding: EdgeInsets.fromLTRB(20, 0, 20, 12),
        child: Text(
          'Swipe right to edit · left for actions',
          style: TextStyle(fontSize: 12),
        ),
      ),
      Expanded(
        child: LayoutBuilder(
          builder: (panelContext, viewport) {
            final panelColor = TransactionSwipeSurface.of(panelContext);
            final rowHeight = ((viewport.maxHeight - 8) / 11)
                .clamp(48.0, 64.0)
                .toDouble();
            if (data.entries.isEmpty)
              return const Center(
                child: Text('No transactions yet. Enter an amount to begin.'),
              );
            return Stack(
              children: [
                ListView.builder(
                  key: const ValueKey('recent-transactions'),
                  controller: _recentController,
                  reverse: true,
                  physics: const AlwaysScrollableScrollPhysics(
                    parent: ClampingScrollPhysics(),
                  ),
                  padding: const EdgeInsets.only(bottom: 8),
                  itemCount: data.entries.length,
                  itemBuilder: (_, index) => _entryRow(
                    data.entries[index],
                    data,
                    minHeight: rowHeight,
                    contentInset: 20,
                  ),
                ),
                Positioned(
                  top: 0,
                  left: 0,
                  right: 0,
                  height: 32,
                  child: IgnorePointer(
                    child: ExcludeSemantics(
                      child: DecoratedBox(
                        key: const ValueKey('recent-fade-top'),
                        decoration: BoxDecoration(
                          gradient: LinearGradient(
                            begin: Alignment.topCenter,
                            end: Alignment.bottomCenter,
                            stops: const [0, 0.25, 0.5, 0.75, 1],
                            colors: [
                              panelColor,
                              panelColor.withValues(alpha: 0.844),
                              panelColor.withValues(alpha: 0.5),
                              panelColor.withValues(alpha: 0.156),
                              panelColor.withValues(alpha: 0),
                            ],
                          ),
                        ),
                      ),
                    ),
                  ),
                ),
                Positioned(
                  bottom: 0,
                  left: 0,
                  right: 0,
                  height: 32,
                  child: IgnorePointer(
                    child: ExcludeSemantics(
                      child: DecoratedBox(
                        key: const ValueKey('recent-fade-bottom'),
                        decoration: BoxDecoration(
                          gradient: LinearGradient(
                            begin: Alignment.bottomCenter,
                            end: Alignment.topCenter,
                            stops: const [0, 0.25, 0.5, 0.75, 1],
                            colors: [
                              panelColor,
                              panelColor.withValues(alpha: 0.844),
                              panelColor.withValues(alpha: 0.5),
                              panelColor.withValues(alpha: 0.156),
                              panelColor.withValues(alpha: 0),
                            ],
                          ),
                        ),
                      ),
                    ),
                  ),
                ),
              ],
            );
          },
        ),
      ),
    ],
  );

  Widget _buildPage(LedgerSnapshot data, bool wide, int page) => page == 0
      ? KeypadHome(
          data: data,
          history: _recentPanel(data),
          onHistoryOpen: _resetRecent,
          onOpenInsights: () => showInsightsSheet(context),
        )
      : page == 3
      ? const InsightsPanel()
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
        if (!wide && current != 0)
          IconButton(
            tooltip: 'Back to entry',
            onPressed: () => _goToPage(0),
            icon: const Icon(Icons.arrow_back),
          ),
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
        if (current != 0 && current != 3)
          IconButton.filled(
            tooltip: 'Add transaction',
            onPressed: () => showEntryEditor(context, data),
            icon: Icon(Icons.add),
            constraints: BoxConstraints(minWidth: 48, minHeight: 48),
          ),
        if (current != 3) _settingsButton(data),
      ],
    );
  }

  Widget _settingsButton(LedgerSnapshot data) => IconButton(
    tooltip: 'Settings',
    icon: const Icon(Icons.settings_outlined),
    onPressed: () => showTopPanel(
      context,
      name: 'settings',
      builder: (sheetContext, controller) => ListView(
        key: const ValueKey('settings-sheet'),
        controller: controller,
        padding: const EdgeInsets.fromLTRB(24, 24, 24, 16),
        children: [
          Text(
            'Settings',
            style: Theme.of(sheetContext).textTheme.headlineSmall
                ?.copyWith(fontWeight: FontWeight.w800),
          ),
          const SizedBox(height: 24),
          SettingsPanel(
            onPresets: () => showPresetManager(
              sheetContext,
              ref.read(ledgerProvider).asData?.value ?? data,
            ),
            onHistory: () {
              Navigator.pop(sheetContext);
              _goToPage(1);
            },
          ),
        ],
      ),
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
                      Money.formatBalance(data.balance(wallet.id)),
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

  LedgerSnapshot? _tagSnapshot;
  Map<String, String> _tagLabels = {};
  Map<String, String> _transactionTags(LedgerSnapshot data) {
    if (identical(data, _tagSnapshot)) return _tagLabels;
    final names = {
      for (final category in data.categories) category.id: category.name,
    };
    final labels = <String, Set<String>>{};
    for (final item in data.items) {
      final name = names[item.categoryId];
      if (name != null) (labels[item.entryId] ??= <String>{}).add(name);
    }
    _tagSnapshot = data;
    return _tagLabels = {
      for (final entry in labels.entries) entry.key: entry.value.join(', '),
    };
  }

  Widget _entryRow(
    Entry e,
    LedgerSnapshot data, {
    double minHeight = 56,
    double contentInset = 0,
  }) {
    final wallet =
        data.wallets.where((w) => w.id == e.walletId).firstOrNull?.name ??
        'Archived wallet';
    final destination = data.wallets
        .where((w) => w.id == e.destinationId)
        .firstOrNull
        ?.name;
    final tags = _transactionTags(data)[e.id];
    return TransactionRow(
      key: ValueKey(e.id),
      entry: e,
      wallet: destination == null ? wallet : '$wallet → $destination',
      tag: tags,
      onThreshold: () {
        if (ref.read(preferencesProvider).asData?.value.haptics ?? true)
          HapticFeedback.selectionClick().ignore();
      },
      minHeight: minHeight,
      contentInset: contentInset,
      onEdit: () => showEntryEditor(context, data, entry: e),
      onDetails: () => _entryDetails(e, data),
      onDelete: () async {
        await _deleteEntry(e);
      },
    );
  }

  Future<bool> _deleteEntry(Entry entry) async {
    if (!mounted) return false;
    try {
      await ref.read(ledgerRepositoryProvider).delete(entry.id);
      return true;
    } catch (_) {
      if (mounted)
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Could not delete. Please try again.')),
        );
      return false;
    }
  }

  Future<void> _entryDetails(Entry e, LedgerSnapshot data) => showDialog<void>(
    context: context,
    animationStyle: AppMotion.overlay(context),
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
            final deleted = await _deleteEntry(e);
            if (deleted && dialogContext.mounted) Navigator.pop(dialogContext);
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
          Text(title, style: TextStyle(fontWeight: FontWeight.w700)),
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
