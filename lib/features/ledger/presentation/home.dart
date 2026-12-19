import '../../onboarding/onboarding.dart';
import '../../../app/currency_scope.dart';

import 'dart:developer' as developer;

import 'package:material_ui/material_ui.dart';

import '../../../app/motion.dart';

import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../app/providers.dart';
import '../../../app/widgets/page_transition.dart';
import '../data/database.dart';
import '../data/ledger_repository.dart';
import 'quick_expenses.dart';
import 'keypad_home.dart';
import 'settings_panel.dart';
import 'list_manager.dart';
import 'insights_panel.dart';
import 'desktop_overview.dart';
import 'transaction_row.dart';
import 'transaction_search_panel.dart';
import 'recent_transactions_list.dart';
import '../../../app/widgets/top_panel.dart';

final _destinations = ['Home', 'Search', 'Wallets', 'Insights', 'Settings'];
final _icons = [
  Icons.space_dashboard_outlined,
  Icons.search_rounded,
  Icons.account_balance_wallet_outlined,
  Icons.bar_chart_rounded,
  Icons.tune_rounded,
];

class HomeScreen extends ConsumerStatefulWidget {
  const HomeScreen({super.key});
  @override
  ConsumerState<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends ConsumerState<HomeScreen> {
  int _page = 0;
  final _editRequest = ValueNotifier<KeypadEditRequest?>(null);
  void _editEntry(Entry entry, LedgerSnapshot data) {
    _goToPage(0);
    _editRequest.value = KeypadEditRequest(entry, data);
  }

  final _recentController = ScrollController();
  void _resetRecent() {
    if (_recentController.hasClients) _recentController.jumpTo(0);
  }

  void _goToPage(int page) {
    if (_page != page) FocusScope.of(context).unfocus();
    setState(() => _page = page);
  }

  var _undoAnchor = GlobalKey();
  late final WalkthroughController _walkthrough;
  @override
  void initState() {
    super.initState();
    _walkthrough = ref.read(walkthroughProvider);
    _walkthrough.attach('practice-undo', _undoAnchor);
  }

  @override
  void dispose() {
    _walkthrough.detach('practice-undo', _undoAnchor);
    _editRequest.dispose();
    _recentController.dispose();
    super.dispose();
  }

  String? _walletFilter;

  @override
  Widget build(BuildContext context) {
    final ledger = ref.watch(ledgerProvider);
    return LayoutBuilder(
      builder: (context, constraints) {
        final wide = constraints.maxWidth >= 900;
        return Focus(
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
                                onPressed: () => ref.invalidate(ledgerProvider),
                                child: Text('Try again'),
                              ),
                            ],
                          ),
                        ),
                        data: (data) => wide
                            ? PageTransition(
                                page: _page,
                                child:
                                    _page == 0 &&
                                        constraints.maxWidth >= 1100 &&
                                        !_walkthrough.practice
                                    ? Row(
                                        children: [
                                          Expanded(
                                            flex: 5,
                                            child: DesktopOverview(
                                              data: data,
                                              onOpenHistory: () => _goToPage(1),
                                              onOpenWallets: () => _goToPage(2),
                                              onOpenInsights: () =>
                                                  _goToPage(3),
                                            ),
                                          ),
                                          const VerticalDivider(width: 1),
                                          Expanded(
                                            flex: 4,
                                            child: _buildPage(
                                              data,
                                              true,
                                              _page,
                                            ),
                                          ),
                                        ],
                                      )
                                    : _buildPage(data, true, _page),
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
    final key = (
      data,
      Theme.of(context),
      CurrencyScope.of(context).code,
      _walletFilter,
    );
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
      const SizedBox(height: 8),
      Expanded(
        child: LayoutBuilder(
          builder: (_, viewport) {
            final rowHeight = (viewport.maxHeight / 11)
                .clamp(48.0, 64.0)
                .toDouble();
            return RecentTransactionsList(
              key: const ValueKey('recent-transactions'),
              entries: data.entries,
              controller: _recentController,
              rowBuilder: (entry) => _entryRow(
                entry,
                data,
                minHeight: rowHeight,
                contentInset: 20,
              ),
            );
          },
        ),
      ),
    ],
  );

  Widget _buildPage(LedgerSnapshot data, bool wide, int page) => page == 0
      ? KeypadHome(
          data: data,
          editRequest: _editRequest,
          history: _recentPanel(data),
          onHistoryOpen: _resetRecent,
          onOpenInsights: () => showInsightsSheet(context),
        )
      : page == 1
      ? TransactionSearchPanel(
          key: const ValueKey('transaction-search'),
          data: data,
          initialWallet: _walletFilter,
          rowBuilder: (entry) =>
              _entryRow(entry, data, minHeight: 56, contentInset: 20),
          onBack: () => _goToPage(0),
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
        if (current != 3) _settingsButton(data),
      ],
    );
  }

  Widget _settingsButton(LedgerSnapshot data) => Builder(
    builder: (context) => WalkthroughTarget(
      id: 'settings',
      child: IconButton(
        tooltip: 'Settings',
        key: const ValueKey('open-settings'),
        style: IconButton.styleFrom(
          foregroundColor: Theme.of(context).colorScheme.onSurface,
          fixedSize: const Size.square(56),
        ),
        icon: const Icon(Icons.settings_rounded, size: 25),
        onPressed: () {
          ref.read(walkthroughProvider).act('settings-opened');
          showTopPanel(
            context,
            name: 'settings',
            builder: (sheetContext, controller) => ListView(
              key: const ValueKey('settings-sheet'),
              controller: controller,
              padding: const EdgeInsets.fromLTRB(24, 24, 24, 16),
              children: [
                Row(
                  children: [
                    Expanded(
                      child: Text(
                        'Settings',
                        style: Theme.of(sheetContext).textTheme.headlineSmall
                            ?.copyWith(fontWeight: FontWeight.w800),
                      ),
                    ),
                    IconButton.filledTonal(
                      tooltip: 'Close settings',
                      onPressed: () => Navigator.pop(sheetContext),
                      icon: const Icon(Icons.close),
                    ),
                  ],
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
          );
        },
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
                      CurrencyScope.of(context)
                          .formatBalance(data.balance(wallet.id)),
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

  Widget _entryRow(
    Entry e,
    LedgerSnapshot data, {
    double minHeight = 56,
    double contentInset = 0,
  }) {
    final wallet = data.walletsById[e.walletId]?.name ?? 'Archived wallet';
    final destination = data.walletsById[e.destinationId]?.name;
    final tags = data.categoryLabelsByEntry[e.id];
    return WalkthroughTarget(
      id: 'practice-row-${e.kind}',
      child: TransactionRow(
        key: ValueKey(e.id),
        entry: e,
        wallet: destination == null ? wallet : '$wallet → $destination',
        tag: tags,
        onThreshold: () {
          if (ref.read(preferencesProvider).asData?.value.haptics ?? true) {
            HapticFeedback.selectionClick().ignore();
          }
        },
        minHeight: minHeight,
        contentInset: contentInset,
        onEdit: () => _editEntry(e, data),
        onDetails: () => _entryDetails(e, data),
        onDelete: () => _deleteEntry(e),
      ),
    );
  }

  Future<bool> _deleteEntry(Entry entry) async {
    if (!mounted) return false;
    try {
      final repository = ref.read(ledgerRepositoryProvider);
      await repository.delete(entry.id);
      if (mounted) {
        _walkthrough.detach('practice-undo', _undoAnchor);
        _undoAnchor = GlobalKey();
        _walkthrough.attach('practice-undo', _undoAnchor);
        _replaceDeletionMessage(
          SnackBar(
            content: const Text('Transaction deleted'),
            persist: false,
            duration: const Duration(seconds: 4),
            action: SnackBarAction(
              key: _undoAnchor,
              label: 'Undo',
              onPressed: () => _undoDeletion(entry.id),
            ),
          ),
        );
      }
      return true;
    } catch (_) {
      if (mounted) {
        _replaceDeletionMessage(
          const SnackBar(
            content: Text('Could not delete. Please try again.'),
            persist: false,
          ),
        );
      }
      return false;
    }
  }

  void _replaceDeletionMessage(SnackBar message) {
    ScaffoldMessenger.of(context)
      ..clearSnackBars()
      ..removeCurrentSnackBar()
      ..showSnackBar(message);
  }

  Future<void> _undoDeletion(String id) async {
    try {
      await ref.read(ledgerRepositoryProvider).restore(id);
    } catch (_) {
      if (mounted) {
        _replaceDeletionMessage(
          SnackBar(
            content: const Text('Could not undo. Try again.'),
            persist: false,
            duration: const Duration(seconds: 4),
            action: SnackBarAction(
              label: 'Retry',
              onPressed: () => _undoDeletion(id),
            ),
          ),
        );
      }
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
                CurrencyScope.of(context).format(e.amount),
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
                    '${item.name} · ${data.categories.where((c) => c.id == item.categoryId).firstOrNull?.name ?? 'No category'}\n${CurrencyScope.of(context).format(item.amount)}',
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
            _editEntry(e, data);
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

  Widget _settings() => SettingsPanel();

  Widget _panel({required Widget child}) => Card(
    child: Padding(padding: EdgeInsets.all(20), child: child),
  );
}
