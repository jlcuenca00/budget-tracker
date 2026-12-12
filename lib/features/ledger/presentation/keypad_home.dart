import 'dart:async';
import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';
import 'package:flutter/services.dart';

import '../../../app/motion.dart';

import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../app/providers.dart';
import '../../../app/feedback.dart';
import '../../../app/widgets/pixel_burst.dart';
import '../../../app/widgets/confirm_key.dart';
import '../../../app/widgets/entry_caret.dart';
import '../../../app/widgets/mode_summary.dart';
import '../../../app/widgets/entry_indicators.dart';
import '../../../core/amount_input.dart';
import '../../../core/money.dart';
import '../data/preferences_repository.dart';
import '../data/database.dart' show QuickExpensePreset;
import '../data/ledger_repository.dart';
import '../domain/ledger.dart';
import 'saved_actions.dart';
import 'entry_details_overlay.dart';
import 'quick_expenses.dart';

class KeypadHome extends ConsumerStatefulWidget {
  const KeypadHome({super.key, required this.data, this.history});
  final LedgerSnapshot data;
  final Widget? history;
  @override
  ConsumerState<KeypadHome> createState() => _KeypadHomeState();
}

class _KeypadHomeState extends ConsumerState<KeypadHome>
    with SingleTickerProviderStateMixin {
  final _input = AmountInput();
  late final _history = AnimationController(
    vsync: this,
    duration: AppMotion.open,
  );
  bool _historyOpen = false;
  bool _detailsOpen = false;
  final _tagAnchor = GlobalKey();
  String? _wallet;
  String? _category;
  EntryKind _kind = EntryKind.expense;
  bool _saving = false;
  String? _error;
  String? _lastId;
  String _lastLabel = '';
  bool _undone = false;
  bool _reversing = false;
  LedgerSnapshot? _summaryData;
  DateTime? _summaryDay;
  int _balance = 0;
  int _today = 0;

  Future<void> _reverse() async {
    final id = _lastId;
    if (id == null || _reversing || _saving) {
      return;
    }
    setState(() {
      _reversing = true;
      _error = null;
    });
    try {
      final repository = ref.read(ledgerRepositoryProvider);
      if (_undone) {
        await repository.restore(id);
      } else {
        await repository.delete(id);
      }
      if (mounted) {
        setState(() => _undone = !_undone);
      }
    } catch (_) {
      if (mounted) {
        setState(() => _error = 'Could not change this entry. Try again.');
      }
    } finally {
      if (mounted) {
        setState(() => _reversing = false);
      }
    }
  }

  Future<void> _saved(String id, int amount, EntryKind kind) async {
    // Acknowledgment failure must never turn a committed save into a reported failure.
    String label = 'Entry saved · details in Activity';
    var actualAmount = amount;
    var actualKind = kind;
    var hasRecord = false;
    try {
      final entry = await ref.read(ledgerRepositoryProvider).findActive(id);
      if (entry != null) {
        hasRecord = true;
        actualAmount = entry.amount;
        actualKind = EntryKind.values.firstWhere((k) => k.name == entry.kind);
        final wallet =
            widget.data.wallets
                .where((w) => w.id == entry.walletId)
                .firstOrNull
                ?.name ??
            'Wallet';
        label =
            '${actualKind == EntryKind.income ? 'Income' : 'Expense'} ${Money.format(actualAmount)} · $wallet';
      }
    } catch (_) {}
    if (!mounted) return;
    setState(() {
      _lastId = id;
      _lastLabel = label;
      _undone = false;
    });
    if (hasRecord) {
      _celebrate(actualAmount, actualKind);
    }
  }

  int _burst = 0;
  String _burstLabel = '';
  bool _burstIncome = false;

  AppPreferences get _prefs =>
      ref.read(preferencesProvider).asData?.value ?? const AppPreferences();
  Future<void> _remember(Future<void> action) async {
    try {
      await action;
    } catch (_) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('Could not remember setting. Please try again.'),
          ),
        );
      }
    }
  }

  final _keyWidgets = <String, ({bool enabled, Widget widget})>{};

  Widget _digitKey(String label, bool enabled) {
    final cached = _keyWidgets[label];
    if (cached != null && cached.enabled == enabled) return cached.widget;
    final key = _Key(
      label: label,
      enabled: enabled,
      press: () => _press(label),
      clear: label == 'backspace' ? () => _press('C') : null,
    );
    _keyWidgets[label] = (enabled: enabled, widget: key);
    return key;
  }

  void _press(String key) {
    if (_saving) {
      return;
    }
    ScaffoldMessenger.of(context).removeCurrentSnackBar();
    setState(() {
      _input.press(key);
      _error = _input.message;
    });
    unawaited(GameFeedback.play(_prefs, 'tap'));
  }

  void _celebrate(int amount, EntryKind kind) {
    unawaited(GameFeedback.play(_prefs, kind.name));
    setState(() {
      _burst++;
      _burstIncome = kind == EntryKind.income;
      _burstLabel = '${_burstIncome ? '+' : '−'}${Money.format(amount)}';
    });
  }

  Future<void> _save() async {
    if (_saving || _reversing || _input.minor == null) {
      return;
    }
    final amount = _input.minor!;
    final wallet =
        widget.data.activeWallets.where((w) => w.id == _wallet).firstOrNull ??
        widget.data.activeWallets.firstOrNull;
    if (wallet == null) {
      setState(() => _error = 'Add a wallet first.');
      return;
    }
    final kind = _kind;
    final title =
        widget.data.categories
            .where((c) => c.id == _category)
            .firstOrNull
            ?.name ??
        (kind == EntryKind.expense ? 'Expense' : 'Income');
    setState(() {
      _saving = true;
      _error = null;
    });
    try {
      final id = await ref
          .read(ledgerRepositoryProvider)
          .create(
            EntryDraft(
              kind: kind,
              walletId: wallet.id,
              amount: amount,
              title: title,
              occurredAt: DateTime.now(),
              items: [
                SplitItem(name: title, amount: amount, categoryId: _category),
              ],
            ),
          );
      if (!mounted) {
        return;
      }
      setState(() {
        _input.clear();
        _category = null;
        _wallet = wallet.id;
      });
      await _saved(id, amount, kind);
    } catch (_) {
      if (mounted) {
        setState(
          () => _error = 'Not saved. Your amount is still here. Try again.',
        );
      }
    } finally {
      if (mounted) {
        setState(() => _saving = false);
      }
    }
  }

  void _presets() {
    ScaffoldMessenger.of(context).removeCurrentSnackBar();
    showModalBottomSheet<void>(
      context: context,
      sheetAnimationStyle: AppMotion.overlay(context, sheet: true),
      isScrollControlled: true,
      useSafeArea: true,
      builder: (sheetContext) => Padding(
        padding: EdgeInsets.fromLTRB(
          20,
          12,
          20,
          24 + MediaQuery.viewPaddingOf(sheetContext).bottom,
        ),
        child: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Align(
                alignment: Alignment.centerRight,
                child: IconButton(
                  tooltip: 'Close quick presets',
                  onPressed: () => Navigator.pop(sheetContext),
                  icon: const Icon(Icons.close),
                ),
              ),
              QuickExpenses(
                data: widget.data,
                onSaved: (id, amount) async {
                  if (!mounted) {
                    return;
                  }
                  await _saved(id, amount, EntryKind.expense);
                  if (sheetContext.mounted) Navigator.pop(sheetContext);
                },
              ),
            ],
          ),
        ),
      ),
    );
  }

  Future<void> _usePreset(QuickExpensePreset preset) async {
    if (_saving || _reversing) {
      return;
    }
    setState(() {
      _saving = true;
      _error = null;
    });
    try {
      final id = await ref.read(presetRepositoryProvider).use(preset.id);
      if (mounted) {
        await _saved(id, preset.amount, EntryKind.expense);
      }
    } catch (_) {
      if (mounted) {
        setState(() => _error = 'Shortcut was not saved. Try again.');
      }
    } finally {
      if (mounted) {
        setState(() => _saving = false);
      }
    }
  }

  Future<void> _pickDetails() async {
    if (_saving || _reversing || _detailsOpen) return;
    final box = _tagAnchor.currentContext?.findRenderObject() as RenderBox?;
    if (box == null || !box.hasSize) return;
    final anchor = box.localToGlobal(Offset.zero) & box.size;
    setState(() => _detailsOpen = true);
    final scheme = Theme.of(context).colorScheme;
    try {
      await showEntryDetailsOverlay(
        context: context,
        anchor: anchor,
        data: widget.data,
        kind: _kind.name,
        category: _category,
        accent: scheme.brightness == Brightness.dark
            ? scheme.tertiaryContainer
            : const Color(0xFFFF777C),
        onCategory: (id) {
          if (mounted) setState(() => _category = id);
        },
      );
    } finally {
      if (mounted) setState(() => _detailsOpen = false);
    }
  }

  void _showHistory(bool open) {
    if (_saving || _reversing) return;
    setState(() => _historyOpen = open);
    _history.animateTo(
      open ? 1 : 0,
      duration: AppMotion.duration(
        context,
        open ? AppMotion.open : AppMotion.close,
      ),
      curve: open ? AppMotion.enter : AppMotion.exit,
    );
  }

  @override
  void dispose() {
    _history.dispose();
    super.dispose();
  }

  Widget _receipt(ColorScheme scheme) => Column(
    mainAxisSize: MainAxisSize.min,
    children: [
      if (_error != null) Text(_error!, style: TextStyle(color: scheme.error)),
      if (_lastId != null || _saving || _reversing)
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 16),
          child: Row(
            children: [
              Expanded(
                child: Semantics(
                  liveRegion: true,
                  child: Text(
                    _saving
                        ? 'Saving…'
                        : _reversing
                        ? 'Updating entry…'
                        : '${_undone ? 'Undone' : 'Last saved'} · $_lastLabel',
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(fontSize: 12),
                  ),
                ),
              ),
              if (_lastId != null) ...[
                IconButton(
                  tooltip: 'Edit last entry',
                  onPressed: _undone || _saving || _reversing
                      ? null
                      : () => editSavedEntry(
                          Navigator.of(context).context,
                          ref.read(ledgerRepositoryProvider),
                          _lastId!,
                        ),
                  icon: const Icon(Icons.edit_outlined, size: 20),
                ),
                const SizedBox(width: 8),
                TextButton.icon(
                  onPressed: _saving || _reversing ? null : _reverse,
                  icon: Icon(_undone ? Icons.redo : Icons.undo, size: 20),
                  label: Text(_undone ? 'Redo' : 'Undo'),
                ),
              ],
            ],
          ),
        ),
    ],
  );

  Widget _historyOverlay(
    ColorScheme scheme,
    Color background,
    double height,
  ) => AnimatedBuilder(
    animation: _history,
    child: Material(
      color: background,
      child: SafeArea(
        bottom: false,
        child: Column(
          children: [
            GestureDetector(
              key: const ValueKey('history-drag-handle'),
              behavior: HitTestBehavior.opaque,
              onVerticalDragUpdate: (detail) {
                _history.stop();
                _history.value = (_history.value + detail.delta.dy / height)
                    .clamp(0.0, 1.0);
              },
              onVerticalDragCancel: () => _showHistory(true),
              onVerticalDragEnd: (detail) => _showHistory(
                (detail.primaryVelocity ?? 0) > -200 && _history.value > 0.5,
              ),
              child: Align(
                alignment: Alignment.centerRight,
                child: IconButton(
                  key: const ValueKey('history-close'),
                  tooltip: 'Close transactions',
                  onPressed: () => _showHistory(false),
                  icon: const Icon(Icons.keyboard_arrow_up),
                ),
              ),
            ),
            _receipt(scheme),
            Expanded(
              child:
                  widget.history ??
                  const Center(child: Text('No transactions yet.')),
            ),
          ],
        ),
      ),
    ),
    builder: (_, child) => Offstage(
      offstage: _history.value == 0,
      child: TickerMode(
        enabled: _history.value > 0,
        child: IgnorePointer(
          ignoring: _history.value < 1,
          child: Transform.translate(
            offset: Offset(0, -height * (1 - _history.value)),
            child: SizedBox(key: const ValueKey('history-panel'), child: child),
          ),
        ),
      ),
    ),
  );

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final dark = scheme.brightness == Brightness.dark;
    final income = _kind == EntryKind.income;
    final busy = _saving || _reversing;
    final prefs =
        ref.watch(preferencesProvider).asData?.value ?? const AppPreferences();
    final presets =
        ref.watch(presetsProvider).asData?.value ?? <QuickExpensePreset>[];
    final data = widget.data;
    final wallets = data.activeWallets;
    final activeId = wallets.any((w) => w.id == _wallet)
        ? _wallet
        : wallets.any((w) => w.id == prefs.walletId)
        ? prefs.walletId
        : wallets.firstOrNull?.id;
    if (ref.watch(preferencesProvider).hasValue || _wallet != null) {
      _wallet = activeId;
    }
    final walletName =
        wallets.where((w) => w.id == activeId).firstOrNull?.name ?? 'No wallet';
    final categoryName = data.activeCategories
        .where((c) => c.id == _category && c.kind == _kind.name)
        .firstOrNull
        ?.name;
    if (categoryName == null) _category = null;
    final now = DateTime.now();
    final day = DateTime(now.year, now.month, now.day);
    if (!identical(_summaryData, data) || _summaryDay != day) {
      _summaryData = data;
      _summaryDay = day;
      _balance = data.wallets.fold<int>(0, (v, w) => v + data.balance(w.id));
      final start = day.millisecondsSinceEpoch;
      final end = DateTime(
        now.year,
        now.month,
        now.day + 1,
      ).millisecondsSinceEpoch;
      _today = data.entries
          .where(
            (e) =>
                e.kind == 'expense' &&
                e.occurredAt >= start &&
                e.occurredAt < end,
          )
          .fold<int>(0, (v, e) => v + e.amount);
    }
    final accent = dark ? scheme.tertiaryContainer : const Color(0xFFFF777C);
    final panel = dark ? scheme.surfaceContainerLow : const Color(0xFFFFF0E8);
    final keypadColor = dark ? scheme.surface : Colors.white;
    final summaryColor = dark
        ? (income ? scheme.secondaryContainer : scheme.tertiaryContainer)
        : (income ? const Color(0xFFDDECCB) : const Color(0xFFFFC6C5));
    final entry = LayoutBuilder(
      builder: (context, constraints) {
        final scale = MediaQuery.textScalerOf(context).scale(14) / 14;
        final scroll = constraints.maxHeight < 650 || scale > 1.2;
        final height = scroll
            ? math.max(constraints.maxHeight, 740 * scale)
            : constraints.maxHeight;
        final drawerHeight = MediaQuery.sizeOf(context).height;
        final walletControl = PopupMenuButton<String>(
          key: const ValueKey('wallet-selector'),
          tooltip: 'Choose wallet',
          enabled: !busy,
          popUpAnimationStyle: AppMotion.overlay(context),
          initialValue: activeId,
          onSelected: (id) {
            setState(() => _wallet = id);
            _remember(ref.read(preferencesRepositoryProvider).setWallet(id));
          },
          itemBuilder: (_) => [
            for (final wallet in wallets)
              PopupMenuItem<String>(
                key: ValueKey('pay-${wallet.id}'),
                value: wallet.id,
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Icon(
                      wallet.id == activeId
                          ? Icons.check
                          : Icons.account_balance_wallet_outlined,
                      size: 20,
                    ),
                    const SizedBox(width: 12),
                    Flexible(child: Text(wallet.name)),
                  ],
                ),
              ),
          ],
          child: ConstrainedBox(
            constraints: const BoxConstraints(
              minWidth: 48,
              minHeight: 48,
              maxWidth: 100,
            ),
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 8),
              child: Center(
                widthFactor: 1,
                heightFactor: 1,
                child: Text(
                  walletName,
                  key: const ValueKey('current-wallet'),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(color: scheme.primary),
                ),
              ),
            ),
          ),
        );
        final tagControl = SizedBox.square(
          key: _tagAnchor,
          dimension: 64 * math.min(scale, 1.8),
          child: IconButton.filled(
            key: const ValueKey('entry-category'),
            tooltip: categoryName == null
                ? 'Category'
                : 'Category: $categoryName',
            style: IconButton.styleFrom(
              backgroundColor: accent,
              foregroundColor: scheme.onSurface,
              shape: const CircleBorder(),
            ),
            onPressed: busy ? null : _pickDetails,
            icon: const Icon(Icons.sell_outlined, size: 25),
          ),
        );
        final content = SizedBox(
          height: height,
          child: Column(
            children: [
              Expanded(
                flex: 46,
                child: Semantics(
                  liveRegion: true,
                  label: _saving
                      ? 'Saving'
                      : _error ?? (_lastId == null ? '' : 'Saved $_lastLabel'),
                  child: Container(
                    key: const ValueKey('entry-panel'),
                    decoration: BoxDecoration(
                      color: panel,
                      borderRadius: const BorderRadius.vertical(
                        bottom: Radius.circular(24),
                      ),
                    ),
                    child: Stack(
                      children: [
                        Column(
                          children: [
                            Padding(
                              padding: const EdgeInsets.fromLTRB(24, 24, 16, 0),
                              child: Row(
                                children: [
                                  Expanded(
                                    child: ModeSummary(
                                      income: income,
                                      amount: income ? _balance : _today,
                                      color: summaryColor,
                                      height: 68 * math.min(scale, 1.8),
                                    ),
                                  ),
                                  IconButton(
                                    key: const ValueKey('toggle-entry-mode'),
                                    tooltip: income
                                        ? 'Switch to expenses'
                                        : 'Switch to income',
                                    onPressed: busy
                                        ? null
                                        : () => setState(() {
                                            _kind = income
                                                ? EntryKind.expense
                                                : EntryKind.income;
                                            _category = null;
                                          }),
                                    icon: const Icon(Icons.swap_vert, size: 28),
                                  ),
                                ],
                              ),
                            ),
                            Expanded(
                              child: Padding(
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 28,
                                  vertical: 12,
                                ),
                                child: Align(
                                  alignment: Alignment.centerRight,
                                  child: Semantics(
                                    label:
                                        '${_kind.name} amount ${_input.text} pesos',
                                    excludeSemantics: true,
                                    child: FittedBox(
                                      fit: BoxFit.scaleDown,
                                      child: Row(
                                        mainAxisSize: MainAxisSize.min,
                                        children: [
                                          Text(
                                            '${income ? '+' : '−'}₱${_input.text}',
                                            key: const ValueKey(
                                              'keypad-amount',
                                            ),
                                            style: const TextStyle(
                                              fontSize: 60,
                                              fontWeight: FontWeight.w800,
                                              letterSpacing: -1,
                                            ),
                                          ),
                                          const SizedBox(width: 4),
                                          EntryCaret(
                                            key: const ValueKey('amount-caret'),
                                            revision:
                                                '${_kind.name}:${_input.text}',
                                            color: scheme.onSurface,
                                            active:
                                                !busy &&
                                                !_historyOpen &&
                                                !_detailsOpen,
                                          ),
                                        ],
                                      ),
                                    ),
                                  ),
                                ),
                              ),
                            ),
                            if (_error != null)
                              Padding(
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 24,
                                ),
                                child: Text(
                                  _error!,
                                  style: TextStyle(
                                    color: scheme.error,
                                    fontSize: 12,
                                  ),
                                ),
                              ),
                            Padding(
                              padding: const EdgeInsets.fromLTRB(24, 0, 24, 0),
                              child: SizedBox(
                                height:
                                    (scale > 1.2 ? 112 : 88) *
                                    math.min(scale, 1.8),
                                child: Row(
                                  children: [
                                    Expanded(
                                      child: SingleChildScrollView(
                                        scrollDirection: Axis.horizontal,
                                        child: Row(
                                          mainAxisSize: MainAxisSize.min,
                                          spacing: 8,
                                          children: [
                                            if (presets.isEmpty)
                                              SizedBox.square(
                                                dimension:
                                                    64 * math.min(scale, 1.8),
                                                child: IconButton.filled(
                                                  tooltip:
                                                      'Add expense shortcut',
                                                  onPressed: busy
                                                      ? null
                                                      : _presets,
                                                  icon: const Icon(
                                                    Icons.bolt_rounded,
                                                  ),
                                                ),
                                              ),
                                            for (final preset in presets)
                                              SizedBox.square(
                                                dimension:
                                                    80 * math.min(scale, 1.8),
                                                child: _PresetCircle(
                                                  preset: preset,
                                                  wallet:
                                                      data.wallets
                                                          .where(
                                                            (w) =>
                                                                w.id ==
                                                                preset.walletId,
                                                          )
                                                          .firstOrNull
                                                          ?.name ??
                                                      'Unavailable',
                                                  showWallet:
                                                      preset.walletId !=
                                                      activeId,
                                                  color: accent,
                                                  onPressed: busy
                                                      ? null
                                                      : () =>
                                                            _usePreset(preset),
                                                ),
                                              ),
                                          ],
                                        ),
                                      ),
                                    ),
                                    const SizedBox(width: 12),
                                    EntryIndicators(
                                      key: const ValueKey('entry-indicators'),
                                      visible: _input.text != '0',
                                      child: scale > 1.2
                                          ? Column(
                                              mainAxisAlignment:
                                                  MainAxisAlignment.center,
                                              children: [
                                                tagControl,
                                                walletControl,
                                              ],
                                            )
                                          : Row(
                                              mainAxisSize: MainAxisSize.min,
                                              children: [
                                                walletControl,
                                                const SizedBox(width: 8),
                                                tagControl,
                                              ],
                                            ),
                                    ),
                                  ],
                                ),
                              ),
                            ),
                            Focus(
                              child: Semantics(
                                label: 'Recent transactions',
                                value: _historyOpen ? 'Expanded' : 'Collapsed',
                                increasedValue: 'Expanded',
                                decreasedValue: 'Collapsed',
                                hint: 'Drag down to show transactions. Drag up to return to the keypad.',
                                onIncrease: () => _showHistory(true),
                                onDecrease: () => _showHistory(false),
                                child: GestureDetector(
                                  key: const ValueKey('history-handle'),
                                  behavior: HitTestBehavior.opaque,
                                  onVerticalDragUpdate: busy
                                      ? null
                                      : (detail) {
                                          _history.stop();
                                          _history.value =
                                              (_history.value +
                                                      detail.delta.dy /
                                                          drawerHeight)
                                                  .clamp(0.0, 1.0);
                                        },
                                  onVerticalDragCancel: busy
                                      ? null
                                      : () => _showHistory(_historyOpen),
                                  onVerticalDragEnd: busy
                                      ? null
                                      : (detail) => _showHistory(
                                          (detail.primaryVelocity ?? 0) > 200 ||
                                              ((detail.primaryVelocity ?? 0) >=
                                                      -200 &&
                                                  _history.value >
                                                      (_historyOpen
                                                          ? 0.75
                                                          : 0.25)),
                                        ),
                                  child: SizedBox(
                                    height: 48,
                                    width: double.infinity,
                                    child: Center(
                                      child: Container(
                                        width: 62,
                                        height: 5,
                                        decoration: BoxDecoration(
                                          color: scheme.onSurfaceVariant
                                              .withValues(alpha: 0.5),
                                          borderRadius: BorderRadius.circular(
                                            8,
                                          ),
                                        ),
                                      ),
                                    ),
                                  ),
                                ),
                              ),
                            ),
                          ],
                        ),
                        if (_burst > 0)
                          Positioned(
                            key: const ValueKey('top-save-effect'),
                            top: 0,
                            left: 0,
                            right: 0,
                            height: 180,
                            child: PixelBurst(
                              key: ValueKey(_burst),
                              label: _burstLabel,
                              income: _burstIncome,
                              reducedMotion: MediaQuery.disableAnimationsOf(
                                context,
                              ),
                            ),
                          ),
                      ],
                    ),
                  ),
                ),
              ),
              Expanded(
                flex: 54,
                child: ClipRect(
                  child: Stack(
                    children: [
                      Positioned.fill(
                        child: AnimatedBuilder(
                          animation: _history,
                          child: Container(
                            color: keypadColor,
                            padding: const EdgeInsets.fromLTRB(16, 24, 16, 16),
                            child: Row(
                              crossAxisAlignment: CrossAxisAlignment.stretch,
                              children: [
                                Expanded(
                                  flex: 3,
                                  child: Column(
                                    children: [
                                      for (final row in [
                                        ['7', '8', '9'],
                                        ['4', '5', '6'],
                                        ['1', '2', '3'],
                                      ])
                                        Expanded(
                                          child: Row(
                                            children: [
                                              for (final digit in row)
                                                Expanded(
                                                  child: _digitKey(
                                                    digit,
                                                    !busy,
                                                  ),
                                                ),
                                            ],
                                          ),
                                        ),
                                      Expanded(
                                        child: Row(
                                          children: [
                                            Expanded(
                                              flex: 2,
                                              child: _digitKey('0', !busy),
                                            ),
                                            Expanded(
                                              child: _digitKey('.', !busy),
                                            ),
                                          ],
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                                Expanded(
                                  child: Column(
                                    crossAxisAlignment:
                                        CrossAxisAlignment.stretch,
                                    children: [
                                      Expanded(
                                        child: _digitKey('backspace', !busy),
                                      ),
                                      Expanded(
                                        flex: 3,
                                        child: Padding(
                                          padding: const EdgeInsets.all(4),
                                          child: ConfirmKey(
                                            label: 'Save ${_kind.name}',
                                            background: dark
                                                ? scheme.tertiaryContainer
                                                : const Color(0xFFFFDCC5),
                                            foreground: scheme.onSurface,
                                            saving: _saving,
                                            onPressed:
                                                busy ||
                                                    _input.minor == null ||
                                                    activeId == null
                                                ? null
                                                : _save,
                                          ),
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                              ],
                            ),
                          ),
                          builder: (_, child) => ExcludeSemantics(
                            excluding: _history.value > 0,
                            child: IgnorePointer(
                              ignoring: _history.value > 0,
                              child: child,
                            ),
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ],
          ),
        );
        return PopScope(
          canPop: !_historyOpen,
          onPopInvokedWithResult: (didPop, _) {
            if (!didPop && _historyOpen) _showHistory(false);
          },
          child: scroll ? SingleChildScrollView(child: content) : content,
        );
      },
    );
    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: SystemUiOverlayStyle(
        statusBarColor: Colors.transparent,
        systemStatusBarContrastEnforced: false,
        statusBarIconBrightness: dark ? Brightness.light : Brightness.dark,
        statusBarBrightness: dark ? Brightness.dark : Brightness.light,
      ),
      child: LayoutBuilder(
        builder: (context, viewport) => ClipRect(
          child: Stack(
            children: [
              Positioned.fill(
                child: AnimatedBuilder(
                  animation: _history,
                  child: ColoredBox(
                    key: const ValueKey('entry-background'),
                    color: panel,
                    child: SafeArea(bottom: false, child: entry),
                  ),
                  builder: (_, child) => ExcludeSemantics(
                    excluding: _history.value > 0,
                    child: IgnorePointer(
                      ignoring: _history.value > 0,
                      child: child,
                    ),
                  ),
                ),
              ),
              Positioned.fill(
                child: _historyOverlay(scheme, keypadColor, viewport.maxHeight),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _Key extends StatelessWidget {
  const _Key({
    required this.label,
    required this.enabled,
    required this.press,
    this.clear,
  });
  final String label;
  final bool enabled;
  final VoidCallback press;
  final VoidCallback? clear;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final shape = label == '0' ? const StadiumBorder() : const CircleBorder();
    final color = scheme.brightness == Brightness.dark
        ? scheme.surfaceContainerHigh
        : label == 'backspace'
        ? const Color(0xFFFFDCC5)
        : const Color(0xFFFFF8F3);
    return Padding(
      padding: const EdgeInsets.all(4),
      child: RepaintBoundary(
        key: ValueKey('paint-key-$label'),
        child: Material(
          color: Colors.transparent,
          child: Ink(
            decoration: ShapeDecoration(color: color, shape: shape),
            child: InkWell(
              key: ValueKey('key-$label'),
              customBorder: shape,
              enableFeedback: false,
              onTap: enabled ? press : null,
              onLongPress: enabled ? clear : null,
              child: Semantics(
                label: label == 'backspace'
                    ? 'Backspace; hold to clear'
                    : label,
                button: true,
                excludeSemantics: true,
                child: Center(
                  child: label == 'backspace'
                      ? const Icon(Icons.backspace_outlined, size: 26)
                      : Text(
                          label,
                          style: const TextStyle(
                            fontSize: 48,
                            fontWeight: FontWeight.w500,
                          ),
                        ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _PresetCircle extends StatelessWidget {
  const _PresetCircle({
    required this.preset,
    required this.wallet,
    required this.onPressed,
    this.showWallet = true,
    required this.color,
  });
  final bool showWallet;
  final Color color;
  final QuickExpensePreset preset;
  final String wallet;
  final VoidCallback? onPressed;

  @override
  Widget build(BuildContext context) {
    final label = '${preset.name} ${Money.format(preset.amount)} · $wallet';
    return Tooltip(
      message: label,
      excludeFromSemantics: true,
      child: OutlinedButton(
        key: ValueKey('direct-${preset.id}'),
        style: OutlinedButton.styleFrom(
          backgroundColor: color,
          foregroundColor: Theme.of(context).colorScheme.onSurface,
          shape: const CircleBorder(),
          padding: const EdgeInsets.all(6),
          side: BorderSide.none,
        ),
        onPressed: onPressed,
        child: Semantics(
          label: 'Record expense: $label',
          excludeSemantics: true,
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Text(
                preset.name,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(
                  fontSize: 14,
                  fontWeight: FontWeight.w600,
                ),
              ),
              const SizedBox(height: 2),
              FittedBox(
                fit: BoxFit.scaleDown,
                child: Text(
                  '−${preset.amount % 100 == 0 ? Money.format(preset.amount).replaceFirst(RegExp(r'\.00$'), '') : Money.format(preset.amount)}',
                  style: const TextStyle(
                    fontSize: 19,
                    fontWeight: FontWeight.w800,
                  ),
                ),
              ),
              if (showWallet)
                Text(
                  wallet,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(fontSize: 11),
                ),
            ],
          ),
        ),
      ),
    );
  }
}
