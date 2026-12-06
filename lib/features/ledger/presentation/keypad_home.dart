import 'dart:async';
import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../app/providers.dart';
import '../../../app/feedback.dart';
import '../../../app/widgets/pixel_burst.dart';
import '../../../core/amount_input.dart';
import '../../../core/money.dart';
import '../data/preferences_repository.dart';
import '../data/ledger_repository.dart';
import '../domain/ledger.dart';
import 'saved_actions.dart';
import 'list_manager.dart';
import 'quick_expenses.dart';

class KeypadHome extends ConsumerStatefulWidget {
  const KeypadHome({super.key, required this.data});
  final LedgerSnapshot data;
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

  Future<void> _reverse() async {
    final id = _lastId;
    if (id == null || _reversing || _saving) return;
    setState(() { _reversing = true; _error = null; });
    try {
      final repository = ref.read(ledgerRepositoryProvider);
      if (_undone) {
        await repository.restore(id);
      } else {
        await repository.delete(id);
      }
      if (mounted) setState(() => _undone = !_undone);
    } catch (_) {
      if (mounted) setState(() => _error = 'Could not change this entry. Try again.');
    } finally {
      if (mounted) setState(() => _reversing = false);
    }
  }

  void _saved(String id, int amount, EntryKind kind) {
    setState(() {
      _lastId = id;
      _lastLabel = '${kind == EntryKind.income ? '+' : '−'}${Money.format(amount)}';
      _undone = false;
    });
    _celebrate(amount, kind);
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
    if (_saving) return;
    ScaffoldMessenger.of(context).removeCurrentSnackBar();
    setState(() {
      _input.press(key);
      _error = null;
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
    if (_saving || _reversing || _input.minor == null) return;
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
      if (!mounted) return;
      setState(() {
        _input.clear();
        _category = null;
        _wallet = wallet.id;
      });
      _saved(id, amount, kind);
    } catch (_) {
      if (mounted) {
        setState(
          () => _error = 'Not saved. Your amount is still here. Try again.',
        );
      }
    } finally {
      if (mounted) setState(() => _saving = false);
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
                onSaved: (id, amount) {
                  if (!mounted) return;
                  _saved(id, amount, EntryKind.expense);
                  Navigator.pop(sheetContext);
                },
              ),
            ],
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final preferenceState = ref.watch(preferencesProvider);
    final prefs = preferenceState.asData?.value ?? const AppPreferences();
    final data = widget.data;
    final wallets = data.activeWallets;
    final activeId = wallets.any((w) => w.id == _wallet)
        ? _wallet
        : wallets.any((w) => w.id == prefs.walletId)
        ? prefs.walletId
        : wallets.firstOrNull?.id;
    // Keep this local selection through saves and preference stream rebuilds.
    if (preferenceState.hasValue || _wallet != null) _wallet = activeId;
    final balance = data.wallets.fold<int>(0, (v, w) => v + data.balance(w.id));
    final now = DateTime.now();
    final start = DateTime(now.year, now.month, now.day).millisecondsSinceEpoch;
    final end = DateTime(
      now.year,
      now.month,
      now.day + 1,
    ).millisecondsSinceEpoch;
    final today = data.entries
        .where(
          (e) =>
              e.kind == 'expense' &&
              e.occurredAt >= start &&
              e.occurredAt < end,
        )
        .fold<int>(0, (v, e) => v + e.amount);
    final categories = data.activeCategories
        .where((c) => c.kind == _kind.name)
        .toList();
    if (!categories.any((c) => c.id == _category)) _category = null;
    return LayoutBuilder(
      builder: (context, constraints) {
        final scale = MediaQuery.textScalerOf(context).scale(14) / 14;
        final needsScroll = constraints.maxHeight < 540 || scale > 1.2;
        Widget content = Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'Balance · all wallets',
                        style: TextStyle(
                          fontSize: 11,
                          color: scheme.onSurfaceVariant,
                        ),
                      ),
                      FittedBox(
                        fit: BoxFit.scaleDown,
                        child: Text(
                          Money.format(balance),
                          style: const TextStyle(
                            fontSize: 16,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.end,
                    children: [
                      Text(
                        'Spent today',
                        style: TextStyle(
                          fontSize: 11,
                          color: scheme.onSurfaceVariant,
                        ),
                      ),
                      FittedBox(
                        fit: BoxFit.scaleDown,
                        child: Text(
                          Money.format(today),
                          style: const TextStyle(
                            fontSize: 16,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
                IconButton(
                  tooltip: prefs.sound
                      ? 'Mute sound effects'
                      : 'Enable sound effects',
                  onPressed: () => _remember(
                    ref
                        .read(preferencesRepositoryProvider)
                        .setSound(!prefs.sound),
                  ),
                  icon: Icon(
                    prefs.sound
                        ? Icons.volume_up_outlined
                        : Icons.volume_off_outlined,
                    size: 20,
                  ),
                ),
              ],
            ),
            const SizedBox(height: 8),
            SizedBox(
              width: double.infinity,
              child: Wrap(
                alignment: WrapAlignment.spaceBetween,
                crossAxisAlignment: WrapCrossAlignment.center,
                spacing: 8,
                runSpacing: 4,
                children: [
                  ChoiceChip(
                    key: const ValueKey('mode-expense'),
                    label: const Text('Expense'),
                    selected: _kind == EntryKind.expense,
                    onSelected: _saving
                        ? null
                        : (_) => setState(() {
                            _kind = EntryKind.expense;
                            _category = null;
                          }),
                  ),
                  ChoiceChip(
                    key: const ValueKey('mode-income'),
                    label: const Text('Income'),
                    selected: _kind == EntryKind.income,
                    onSelected: _saving
                        ? null
                        : (_) => setState(() {
                            _kind = EntryKind.income;
                            _category = null;
                          }),
                  ),
                  FloatingActionButton.small(
                    heroTag: 'presets',
                    tooltip: 'Quick presets',
                    onPressed: _saving ? null : _presets,
                    child: const Icon(Icons.bolt_rounded),
                  ),
                ],
              ),
            ),
            Expanded(
              child: Center(
                child: Semantics(
                  label: 'Amount ${_input.text} pesos',
                  excludeSemantics: true,
                  child: FittedBox(
                    fit: BoxFit.scaleDown,
                    child: Text(
                      '₱${_input.text}',
                      key: const ValueKey('keypad-amount'),
                      style: const TextStyle(
                        fontSize: 48,
                        letterSpacing: -2,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                  ),
                ),
              ),
            ),
            SizedBox(
              height: 48 * math.min(scale, 1.8),
              child: ListView(
                scrollDirection: Axis.horizontal,
                children: [
                  for (final wallet in wallets)
                    Padding(
                      padding: const EdgeInsets.only(right: 8),
                      child: ChoiceChip(
                        key: ValueKey('pay-${wallet.id}'),
                        label: Text(wallet.name),
                        selected: activeId == wallet.id,
                        onSelected: _saving
                            ? null
                            : (_) {
                                setState(() => _wallet = wallet.id);
                                _remember(
                                  ref
                                      .read(preferencesRepositoryProvider)
                                      .setWallet(wallet.id),
                                );
                              },
                      ),
                    ),
                  IconButton(
                    tooltip: 'Edit wallets',
                    onPressed: _saving
                        ? null
                        : () => showListManager(context, wallets: true),
                    icon: const Icon(Icons.tune, size: 20),
                  ),
                ],
              ),
            ),
            SizedBox(
              height: 42 * math.min(scale, 1.8),
              child: ListView(
                scrollDirection: Axis.horizontal,
                children: [
                  Padding(
                    padding: const EdgeInsets.only(right: 6),
                    child: ChoiceChip(
                      label: const Text('No category'),
                      selected: _category == null,
                      onSelected: _saving
                          ? null
                          : (_) => setState(() => _category = null),
                    ),
                  ),
                  for (final category in categories)
                    Padding(
                      padding: const EdgeInsets.only(right: 6),
                      child: ChoiceChip(
                        key: ValueKey('pick-${category.id}'),
                        label: Text(category.name),
                        selected: _category == category.id,
                        onSelected: _saving
                            ? null
                            : (_) => setState(() => _category = category.id),
                      ),
                    ),
                  IconButton(
                    tooltip: 'Edit categories',
                    onPressed: _saving
                        ? null
                        : () => showListManager(context, wallets: false),
                    icon: const Icon(Icons.tune, size: 18),
                  ),
                ],
              ),
            ),
            if (_error != null)
              Text(_error!, style: TextStyle(color: scheme.error)),
            const SizedBox(height: 4),
            Expanded(
              flex: 3,
              child: Column(
                children: [
            for (final row in [
              ['7', '8', '9'],
              ['4', '5', '6'],
              ['1', '2', '3'],
              ['.', '0', 'backspace'],
            ]) ...[
              Expanded(
                child: Row(
                children: [
                  for (final key in row)
                    Expanded(
                      child: Padding(
                        padding: const EdgeInsets.all(3),
                        child: _Key(
                          label: key,
                          enabled: !_saving,
                          scale: scale,
                          press: () => _press(key),
                          clear: key == 'backspace' ? () => _press('C') : null,
                        ),
                      ),
                    ),
                ],
                ),
              ),
            ],
                ],
              ),
            ),
            SizedBox(
              height: 48,
              child: Row(children: [
                Expanded(child: Text(
                  _lastId == null ? 'Ready when you are' : '${_undone ? 'Undone' : 'Saved'} · $_lastLabel',
                  maxLines: 1, overflow: TextOverflow.ellipsis,
                  style: TextStyle(color: scheme.onSurfaceVariant, fontSize: 12),
                )),
                if (_lastId != null) ...[
                  IconButton(
                    tooltip: 'Edit last entry',
                    onPressed: _undone || _saving || _reversing ? null : () => editSavedEntry(
                      Navigator.of(context).context,
                      ref.read(ledgerRepositoryProvider), _lastId!),
                    icon: const Icon(Icons.edit_outlined, size: 20),
                  ),
                  TextButton.icon(
                    onPressed: _saving || _reversing ? null : _reverse,
                    icon: Icon(_undone ? Icons.redo : Icons.undo, size: 20),
                    label: Text(_undone ? 'Redo' : 'Undo'),
                  ),
                ],
              ]),
            ),
            FilledButton.icon(
              key: const ValueKey('keypad-save'),
              onPressed: _saving || _reversing || _input.minor == null || activeId == null
                  ? null
                  : _save,
              icon: Icon(
                _kind == EntryKind.expense
                    ? Icons.north_east_rounded
                    : Icons.south_west_rounded,
              ),
              label: Text(_saving ? 'Saving…' : 'Add ${_kind.name}'),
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
                left: 0, right: 0, bottom: 40, height: 220,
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
  const _Key({required this.label, required this.enabled,
    required this.scale, required this.press, this.clear});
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
  Widget build(BuildContext context) => AnimatedScale(
    scale: _pressed ? 0.88 : 1,
    duration: MediaQuery.disableAnimationsOf(context)
        ? Duration.zero : const Duration(milliseconds: 110),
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
        label: widget.label == 'backspace' ? 'Backspace; hold to clear' : widget.label,
        button: true, excludeSemantics: true,
        child: Center(child: widget.label == 'backspace'
          ? const Icon(Icons.backspace_outlined, size: 26)
          : Text(widget.label, style: const TextStyle(fontSize: 36, fontWeight: FontWeight.w500))),
      ),
    ),
    ),
  );
}
