import 'dart:async';
import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../app/providers.dart';
import '../../../app/feedback.dart';
import '../../../app/widgets/pixel_burst.dart';
import '../../../app/widgets/confirm_key.dart';
import '../../../core/amount_input.dart';
import '../../../core/money.dart';
import '../data/preferences_repository.dart';
import '../data/database.dart' show QuickExpensePreset;
import '../data/ledger_repository.dart';
import '../domain/ledger.dart';
import 'saved_actions.dart';
import 'list_manager.dart';
import 'quick_expenses.dart';

class KeypadHome extends ConsumerStatefulWidget {
  const KeypadHome({super.key, required this.data, this.menu});
  final LedgerSnapshot data;
  final Widget? menu;
  @override
  ConsumerState<KeypadHome> createState() => _KeypadHomeState();
}

class _KeypadHomeState extends ConsumerState<KeypadHome> {
  final _input = AmountInput();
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

  Future<void> _pickCategory() async {
    final categories = widget.data.activeCategories
        .where((c) => c.kind == _kind.name)
        .toList();
    final selected = await showModalBottomSheet<String>(
      context: context,
      useSafeArea: true,
      isScrollControlled: true,
      builder: (sheet) => SingleChildScrollView(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                'Optional category',
                style: Theme.of(sheet).textTheme.titleLarge,
              ),
              const SizedBox(height: 16),
              Wrap(
                spacing: 8,
                runSpacing: 8,
                children: [
                  ActionChip(
                    label: const Text('No category'),
                    onPressed: () => Navigator.pop(sheet, ''),
                  ),
                  for (final category in categories)
                    ActionChip(
                      key: ValueKey('pick-${category.id}'),
                      label: Text(category.name),
                      onPressed: () => Navigator.pop(sheet, category.id),
                    ),
                ],
              ),
              TextButton(
                onPressed: () {
                  Navigator.pop(sheet);
                  showListManager(context, wallets: false);
                },
                child: const Text('Edit categories'),
              ),
            ],
          ),
        ),
      ),
    );
    if (mounted && selected != null) {
      setState(() => _category = selected.isEmpty ? null : selected);
    }
  }

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final income = _kind == EntryKind.income;
    final tint = income ? scheme.secondaryContainer : scheme.tertiaryContainer;
    final onTint = income
        ? scheme.onSecondaryContainer
        : scheme.onTertiaryContainer;
    final busy = _saving || _reversing;
    final presets =
        ref.watch(presetsProvider).asData?.value ?? <QuickExpensePreset>[];
    final preferenceState = ref.watch(preferencesProvider);
    final prefs = preferenceState.asData?.value ?? const AppPreferences();
    final data = widget.data;
    final lastEntry = data.entries.where((e) => e.id == _lastId).firstOrNull;
    if (!_undone && lastEntry != null) {
      final wallet =
          data.wallets
              .where((w) => w.id == lastEntry.walletId)
              .firstOrNull
              ?.name ??
          'Wallet';
      final type =
          '${lastEntry.kind[0].toUpperCase()}${lastEntry.kind.substring(1)}';
      _lastLabel = '$type ${Money.format(lastEntry.amount)} · $wallet';
    }
    final wallets = data.activeWallets;
    final activeId = wallets.any((w) => w.id == _wallet)
        ? _wallet
        : wallets.any((w) => w.id == prefs.walletId)
        ? prefs.walletId
        : wallets.firstOrNull?.id;
    // Keep this local selection through saves and preference stream rebuilds.
    if (preferenceState.hasValue || _wallet != null) {
      _wallet = activeId;
    }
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
    final balance = _balance;
    final today = _today;
    final categories = data.activeCategories
        .where((c) => c.kind == _kind.name)
        .toList();
    if (!categories.any((c) => c.id == _category)) {
      _category = null;
    }
    final categoryName = categories
        .where((c) => c.id == _category)
        .firstOrNull
        ?.name;
    return LayoutBuilder(
      builder: (context, constraints) {
        final scale = MediaQuery.textScalerOf(context).scale(14) / 14;
        final needsScroll = constraints.maxHeight < 570 || scale > 1.2;
        Widget content = Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              children: [
                Expanded(
                  child: _Total(label: 'Spent today', amount: today),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: _Total(label: 'Balance', amount: balance),
                ),
                if (widget.menu != null) ...[
                  const SizedBox(width: 8),
                  widget.menu!,
                ],
              ],
            ),
            const SizedBox(height: 8),
            Expanded(
              flex: 2,
              child: Padding(
                key: const ValueKey('entry-panel'),
                padding: const EdgeInsets.symmetric(vertical: 8),
                child: Column(
                  children: [
                    _ModeSwitch(
                      income: income,
                      enabled: !busy,
                      tint: tint,
                      foreground: onTint,
                      onChanged: (value) => setState(() {
                        _kind = value ? EntryKind.income : EntryKind.expense;
                        _category = null;
                      }),
                    ),
                    Expanded(
                      child: Padding(
                        padding: const EdgeInsets.symmetric(horizontal: 4),
                        child: Row(
                          children: [
                            const SizedBox(width: 56),
                            Expanded(
                              child: Column(
                                mainAxisAlignment: MainAxisAlignment.center,
                                children: [
                                  Flexible(
                                    child: Semantics(
                                      label:
                                          '${_kind.name} amount ${_input.text} pesos',
                                      excludeSemantics: true,
                                      child: FittedBox(
                                        fit: BoxFit.scaleDown,
                                        child: Text(
                                          '${income ? '+' : '−'}₱${_input.text}',
                                          key: const ValueKey('keypad-amount'),
                                          style: TextStyle(
                                            fontSize: 44,
                                            letterSpacing: -0.5,
                                            fontWeight: FontWeight.w800,
                                            color: scheme.onSurface,
                                          ),
                                        ),
                                      ),
                                    ),
                                  ),
                                  if (categoryName != null)
                                    Text(
                                      categoryName,
                                      maxLines: 1,
                                      overflow: TextOverflow.ellipsis,
                                      style: TextStyle(
                                        fontSize: 12,
                                        color: scheme.onSurfaceVariant,
                                      ),
                                    ),
                                ],
                              ),
                            ),
                            const SizedBox(width: 8),
                            IconButton(
                              key: const ValueKey('entry-category'),
                              tooltip: categoryName == null
                                  ? 'Choose category (optional)'
                                  : 'Category: $categoryName',
                              onPressed: busy ? null : _pickCategory,
                              icon: const Icon(Icons.sell_outlined, size: 20),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
            SizedBox(
              height: 80 * math.min(scale, 1.8),
              child: Row(
                children: [
                  SizedBox(
                    width: math.min(148, constraints.maxWidth * 0.4),
                    height: 48 * math.min(scale, 1.8),
                    child: PopupMenuButton<String>(
                      key: const ValueKey('wallet-selector'),
                      tooltip: 'Change wallet',
                      initialValue: activeId,
                      enabled: !busy && wallets.isNotEmpty,
                      onSelected: (id) {
                        if (_saving || _reversing) return;
                        setState(() => _wallet = id);
                        _remember(
                          ref.read(preferencesRepositoryProvider).setWallet(id),
                        );
                      },
                      itemBuilder: (_) => [
                        for (final wallet in wallets)
                          PopupMenuItem<String>(
                            key: ValueKey('pay-${wallet.id}'),
                            value: wallet.id,
                            child: Row(
                              children: [
                                Expanded(child: Text(wallet.name)),
                                if (wallet.id == activeId)
                                  const Icon(Icons.check, size: 18),
                              ],
                            ),
                          ),
                      ],
                      child: Padding(
                        padding: const EdgeInsets.symmetric(horizontal: 8),
                        child: Row(
                          children: [
                            const Icon(
                              Icons.account_balance_wallet_outlined,
                              size: 18,
                            ),
                            const SizedBox(width: 8),
                            Expanded(
                              child: Text(
                                wallets
                                        .where((w) => w.id == activeId)
                                        .firstOrNull
                                        ?.name ??
                                    'No wallet',
                                key: const ValueKey('current-wallet'),
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                              ),
                            ),
                            const Icon(Icons.expand_more, size: 18),
                          ],
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: ListView(
                      scrollDirection: Axis.horizontal,
                      children: [
                        if (presets.isEmpty)
                          SizedBox.square(
                            dimension: 80 * math.min(scale, 1.8),
                            child: IconButton.outlined(
                              tooltip: 'Add expense shortcut',
                              style: IconButton.styleFrom(
                                shape: const CircleBorder(),
                              ),
                              onPressed: busy ? null : _presets,
                              icon: const Icon(Icons.bolt_rounded),
                            ),
                          ),
                        for (final preset in presets)
                          Padding(
                            padding: const EdgeInsets.only(right: 8),
                            child: SizedBox.square(
                              dimension: 80 * math.min(scale, 1.8),
                              child: _PresetCircle(
                                preset: preset,
                                wallet:
                                    data.wallets
                                        .where((w) => w.id == preset.walletId)
                                        .firstOrNull
                                        ?.name ??
                                    'Unavailable',
                                onPressed: busy
                                    ? null
                                    : () => _usePreset(preset),
                              ),
                            ),
                          ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
            if (_error != null)
              Semantics(
                liveRegion: true,
                child: Text(_error!, style: TextStyle(color: scheme.error)),
              ),
            SizedBox(
              height: math.max(48, 32 * scale),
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
                            : _lastId == null
                            ? ''
                            : '${_undone ? 'Undone' : 'Last saved'} · $_lastLabel',
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          color: scheme.onSurfaceVariant,
                          fontSize: 12,
                        ),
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
            Expanded(
              flex: 4,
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
                                for (final key in row)
                                  Expanded(
                                    child: _Key(
                                      label: key,
                                      enabled: !busy,
                                      scale: scale,
                                      press: () => _press(key),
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
                                child: _Key(
                                  label: '0',
                                  enabled: !busy,
                                  scale: scale,
                                  press: () => _press('0'),
                                ),
                              ),
                              Expanded(
                                child: _Key(
                                  label: '.',
                                  enabled: !busy,
                                  scale: scale,
                                  press: () => _press('.'),
                                ),
                              ),
                            ],
                          ),
                        ),
                      ],
                    ),
                  ),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        Expanded(
                          child: _Key(
                            label: 'backspace',
                            enabled: !busy,
                            scale: scale,
                            press: () => _press('backspace'),
                            clear: () => _press('C'),
                          ),
                        ),
                        Expanded(
                          flex: 3,
                          child: Padding(
                            padding: const EdgeInsets.all(4),
                            child: ConfirmKey(
                              label: 'Save ${_kind.name}',
                              background: tint,
                              foreground: onTint,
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
          ],
        );
        if (needsScroll) {
          content = SingleChildScrollView(
            child: SizedBox(height: math.max(660, 660 * scale), child: content),
          );
        }
        return Stack(
          children: [
            Positioned.fill(child: content),
            if (_burst > 0)
              Positioned(
                left: 0,
                right: 0,
                bottom: 40,
                height: 220,
                child: RepaintBoundary(
                  child: PixelBurst(
                    key: ValueKey(_burst),
                    label: _burstLabel,
                    income: _burstIncome,
                    reducedMotion: MediaQuery.disableAnimationsOf(context),
                  ),
                ),
              ),
          ],
        );
      },
    );
  }
}

class _Key extends StatefulWidget {
  const _Key({
    required this.label,
    required this.enabled,
    required this.scale,
    required this.press,
    this.clear,
  });
  final String label;
  final bool enabled;
  final double scale;
  final VoidCallback press;
  final VoidCallback? clear;

  @override
  State<_Key> createState() => _KeyState();
}

class _KeyState extends State<_Key> {
  bool _pressed = false;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.all(4),
    child: RepaintBoundary(
      key: ValueKey('paint-key-${widget.label}'),
      child: AnimatedScale(
        scale: _pressed ? 0.96 : 1,
        duration: MediaQuery.disableAnimationsOf(context)
            ? Duration.zero
            : const Duration(milliseconds: 75),
        curve: Curves.easeOutCubic,
        child: Material(
          color: Colors.transparent,
          child: InkWell(
            key: ValueKey('key-${widget.label}'),
            borderRadius: BorderRadius.circular(32),
            enableFeedback: false,
            onTap: widget.enabled ? widget.press : null,
            onLongPress: widget.enabled ? widget.clear : null,
            onHighlightChanged: (pressed) => setState(() => _pressed = pressed),
            child: Semantics(
              label: widget.label == 'backspace'
                  ? 'Backspace; hold to clear'
                  : widget.label,
              button: true,
              excludeSemantics: true,
              child: Center(
                child: widget.label == 'backspace'
                    ? const Icon(Icons.backspace_outlined, size: 26)
                    : Text(
                        widget.label,
                        style: const TextStyle(
                          fontSize: 36,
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

class _Total extends StatelessWidget {
  const _Total({required this.label, required this.amount});
  final String label;
  final int amount;
  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [
      Text(
        label,
        style: TextStyle(
          fontSize: 12,
          color: Theme.of(context).colorScheme.onSurfaceVariant,
        ),
      ),
      FittedBox(
        fit: BoxFit.scaleDown,
        alignment: Alignment.centerLeft,
        child: Text(
          Money.format(amount),
          style: const TextStyle(fontSize: 27, fontWeight: FontWeight.w700),
        ),
      ),
    ],
  );
}

/// Both labels and the moving selection use the same constrained track geometry.
class _ModeSwitch extends StatelessWidget {
  const _ModeSwitch({
    required this.income,
    required this.enabled,
    required this.tint,
    required this.foreground,
    required this.onChanged,
  });
  final bool income;
  final bool enabled;
  final Color tint;
  final Color foreground;
  final ValueChanged<bool> onChanged;

  @override
  Widget build(BuildContext context) {
    final scale = MediaQuery.textScalerOf(context).scale(14) / 14;
    final radius = BorderRadius.circular(24);
    return Container(
      key: const ValueKey('mode-track'),
      height: 48 * math.min(scale, 1.8) + 8,
      padding: const EdgeInsets.all(4),
      decoration: BoxDecoration(
        color: tint,
        borderRadius: BorderRadius.circular(28),
      ),
      child: Stack(
        fit: StackFit.expand,
        children: [
          AnimatedAlign(
            alignment: income ? Alignment.centerRight : Alignment.centerLeft,
            duration: MediaQuery.disableAnimationsOf(context)
                ? Duration.zero
                : const Duration(milliseconds: 140),
            curve: Curves.easeOutCubic,
            child: FractionallySizedBox(
              widthFactor: 0.5,
              heightFactor: 1,
              child: DecoratedBox(
                key: const ValueKey('mode-selection'),
                decoration: BoxDecoration(
                  color: foreground.withValues(alpha: 0.12),
                  borderRadius: radius,
                ),
              ),
            ),
          ),
          Row(
            children: [
              for (final value in [false, true])
                Expanded(
                  child: Semantics(
                    selected: income == value,
                    enabled: enabled,
                    button: true,
                    child: Material(
                      color: Colors.transparent,
                      borderRadius: radius,
                      child: InkWell(
                        key: ValueKey(value ? 'mode-income' : 'mode-expense'),
                        borderRadius: radius,
                        enableFeedback: false,
                        onTap: enabled ? () => onChanged(value) : null,
                        child: Center(
                          child: Padding(
                            padding: const EdgeInsets.symmetric(horizontal: 4),
                            child: FittedBox(
                              fit: BoxFit.scaleDown,
                              child: Row(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  if (scale <= 1.4) ...[
                                    Icon(
                                      value
                                          ? Icons.south_west_rounded
                                          : Icons.north_east_rounded,
                                      size: 18,
                                      color: foreground,
                                    ),
                                    const SizedBox(width: 6),
                                  ],
                                  Text(
                                    value ? 'Income' : 'Expense',
                                    style: TextStyle(
                                      color: foreground,
                                      fontSize: 14,
                                      fontWeight: income == value
                                          ? FontWeight.w600
                                          : FontWeight.w400,
                                    ),
                                  ),
                                ],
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
        ],
      ),
    );
  }
}

class _PresetCircle extends StatelessWidget {
  const _PresetCircle({
    required this.preset,
    required this.wallet,
    required this.onPressed,
  });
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
          shape: const CircleBorder(),
          padding: const EdgeInsets.all(6),
          side: BorderSide(
            color: Theme.of(context).colorScheme.primary
                .withValues(alpha: 0.45),
          ),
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
                style: const TextStyle(fontSize: 12),
              ),
              FittedBox(
                fit: BoxFit.scaleDown,
                child: Text(
                  Money.format(preset.amount),
                  style: const TextStyle(
                    fontSize: 16,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ),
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
