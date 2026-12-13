import 'dart:async';
import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';
import 'package:flutter/services.dart';

import '../../../app/motion.dart';
import 'transaction_swipe.dart';
import '../../../app/typography.dart';

import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../app/providers.dart';
import '../../../app/feedback.dart';
import '../../../app/save_trace.dart';
import '../../../app/widgets/pixel_burst.dart';
import '../../../app/widgets/confirm_key.dart';
import '../../../app/widgets/amount_editor.dart';
import '../../../app/widgets/mode_summary.dart';
import '../../../app/widgets/entry_indicators.dart';
import '../../../app/widgets/pull_down_surface.dart';
import '../../../app/widgets/soft_key_surface.dart';
import '../../../app/widgets/vertical_mode_transition.dart';
import '../../../core/amount_input.dart';
import '../../../core/burst_style.dart';
import '../../../core/money.dart';
import '../data/preferences_repository.dart';
import '../data/database.dart' show QuickExpensePreset, Entry;
import '../data/ledger_repository.dart';
import '../domain/ledger.dart';
import '../domain/entry_edit_plan.dart';
import 'editor_picker.dart';
import 'entry_details_overlay.dart';
import 'quick_expenses.dart';

class KeypadEditRequest {
  const KeypadEditRequest(this.entry, this.data);
  final Entry entry;
  final LedgerSnapshot data;
}

class KeypadHome extends ConsumerStatefulWidget {
  const KeypadHome({
    super.key,
    required this.data,
    this.history,
    this.editRequest,
    this.onHistoryOpen,
    this.onOpenInsights,
  });
  final LedgerSnapshot data;
  final Widget? history;
  final ValueNotifier<KeypadEditRequest?>? editRequest;
  final VoidCallback? onHistoryOpen;
  final VoidCallback? onOpenInsights;
  @override
  ConsumerState<KeypadHome> createState() => _KeypadHomeState();
}

class _KeypadHomeState extends ConsumerState<KeypadHome>
    with SingleTickerProviderStateMixin {
  final _input = AmountInput();
  final _saveTrace = SaveTrace();
  final _entryScroll = ScrollController();
  double _panelTravel = 0;
  final _modeSchemes = <(EntryKind, Brightness), ColorScheme>{};
  late final _history = AnimationController(
    vsync: this,
    duration: AppMotion.open,
  );
  bool _historyOpen = false;
  bool _detailsOpen = false;
  bool _walletOpen = false;
  bool _financeOpen = false;
  final _tagAnchor = GlobalKey();
  final _walletAnchor = GlobalKey();
  String? _wallet;
  String? _category;
  EntryKind _kind = EntryKind.expense;
  bool _saving = false;
  bool _savingPreset = false;
  String? _committedInput;
  int? _previewFloor;
  bool _confirmReleaseDone = true;
  (int, EntryKind)? _pendingCelebration;
  String? _error;
  String? _lastId;
  String _lastLabel = '';
  bool _undone = false;
  Timer? _recoveryTimer;
  final _recoveryVisible = ValueNotifier(false);

  KeypadEditRequest? _editing;
  EntryEditPlan? _editPlan;
  DateTime? _editDate;
  String? _destination;
  bool _categoryChanged = false;
  ({
    String text,
    int cursor,
    EntryKind kind,
    String? wallet,
    String? category,
    String? committed,
    int? floor,
    String? error,
  })?
  _newDraft;

  @override
  void initState() {
    super.initState();
    widget.editRequest?.addListener(_receiveEdit);
    if (widget.editRequest?.value != null) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) _receiveEdit();
      });
    }
  }

  @override
  void didUpdateWidget(covariant KeypadHome oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.editRequest != widget.editRequest) {
      oldWidget.editRequest?.removeListener(_receiveEdit);
      widget.editRequest?.addListener(_receiveEdit);
      _receiveEdit();
    }
  }

  void _receiveEdit() {
    final request = widget.editRequest?.value;
    if (request == null ||
        identical(request, _editing) ||
        _saving ||
        _reversing)
      return;
    if (_editing != null) return; // Never overwrite an unfinished edit.
    final entry = request.entry;
    _newDraft = (
      text: _input.text,
      cursor: _input.cursor,
      kind: _kind,
      wallet: _wallet,
      category: _category,
      committed: _committedInput,
      floor: _previewFloor,
      error: _error,
    );
    final plan = EntryEditPlan(
      originalKind: EntryKind.values.byName(entry.kind),
      originalAmount: entry.amount,
      originalTitle: entry.title,
      originalItems: request.data.items
          .where((i) => i.entryId == entry.id)
          .map(
            (i) => SplitItem(
              name: i.name,
              amount: i.amount,
              categoryId: i.categoryId,
            ),
          )
          .toList(),
    );
    _recoveryTimer?.cancel();
    _recoveryVisible.value = false;
    _burst.value = null;
    setState(() {
      _editing = request;
      _editPlan = plan;
      _kind = EntryKind.values.byName(entry.kind);
      _wallet = entry.walletId;
      _destination = entry.destinationId;
      _category = plan.commonCategory;
      _categoryChanged = false;
      _editDate = DateTime.fromMillisecondsSinceEpoch(entry.occurredAt);
      final whole = entry.amount ~/ 100;
      final cents = entry.amount % 100;
      _input.text = cents == 0
          ? '$whole'
          : '$whole.${cents.toString().padLeft(2, '0')}';
      _input.moveCursor(_input.text.length);
      _input.message = null;
      _committedInput = null;
      _previewFloor = null;
      _error = null;
    });
    _showHistory(false);
  }

  void _finishEditing({bool clearDraft = false}) {
    FocusScope.of(context).unfocus();
    final draft = _newDraft!;
    setState(() {
      _input.text = draft.text;
      _input.moveCursor(draft.cursor);
      _input.message = null;
      _kind = draft.kind;
      _wallet = draft.wallet;
      _category = draft.category;
      _committedInput = draft.committed;
      _previewFloor = draft.floor;
      _error = draft.error;
      _editing = null;
      _editPlan = null;
      _newDraft = null;
      if (clearDraft) {
        _input.clear();
        _category = null;
        _committedInput = null;
        _previewFloor = null;
        _error = null;
      }
    });
    widget.editRequest?.value = null;
  }

  void _cancelEditing() => _finishEditing(clearDraft: true);

  Future<void> _saveEdit() async {
    if (_saving || _reversing || _input.minor == null) return;
    final editing = _editing!;
    setState(() {
      _saving = true;
      _error = null;
    });
    var saved = false;
    try {
      final draft = _editPlan!.draft(
        kind: _kind,
        walletId: _wallet!,
        destinationId: _destination,
        amount: _input.minor!,
        title: _editPlan!.initialNote,
        date: _editDate!,
        categoryId: _category,
        categoryChanged: _categoryChanged,
      );
      await ref.read(ledgerRepositoryProvider).update(editing.entry.id, draft);
      saved = true;
    } catch (_) {
      if (mounted)
        setState(
          () => _error =
              'Changes not saved. Your edits are still here. Try again.',
        );
    } finally {
      if (mounted) {
        setState(() => _saving = false);
        if (saved) _finishEditing();
      }
    }
  }

  Future<void> _pickEditDate({required bool time}) async {
    if (_saving) return;
    FocusScope.of(context).unfocus();
    final original = _editDate!;
    if (time) {
      final picked = await showTimePicker(
        context: context,
        initialTime: TimeOfDay.fromDateTime(original),
      );
      if (mounted && picked != null)
        setState(
          () => _editDate = DateTime(
            original.year,
            original.month,
            original.day,
            picked.hour,
            picked.minute,
          ),
        );
    } else {
      final picked = await showDatePicker(
        context: context,
        initialDate: original,
        firstDate: DateTime(1900),
        lastDate: DateTime(2200),
      );
      if (mounted && picked != null)
        setState(
          () => _editDate = DateTime(
            picked.year,
            picked.month,
            picked.day,
            original.hour,
            original.minute,
            original.second,
            original.millisecond,
          ),
        );
    }
  }

  void _offerRecovery() {
    _saveTrace.finish();
    if (_editing != null) return;
    _recoveryTimer?.cancel();
    _recoveryVisible.value = true;
    _recoveryTimer = Timer(const Duration(seconds: 6), () {
      _recoveryVisible.value = false;
    });
  }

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
    _recoveryTimer?.cancel();
    try {
      final repository = ref.read(ledgerRepositoryProvider);
      if (_undone) {
        await repository.restore(id);
      } else {
        await repository.delete(id);
      }
      if (mounted) {
        setState(() {
          _undone = !_undone;
          _previewFloor = null;
        });
      }
    } catch (_) {
      if (mounted) {
        setState(() => _error = 'Could not change this entry. Try again.');
      }
    } finally {
      if (mounted) {
        setState(() => _reversing = false);
        _offerRecovery();
      }
    }
  }

  void _saved(String id, int amount, EntryKind kind, String walletId) {
    _saveTrace.mark('committed');
    final wallet =
        widget.data.wallets
            .where((wallet) => wallet.id == walletId)
            .firstOrNull
            ?.name ??
        'Wallet';
    setState(() {
      _lastId = id;
      _lastLabel =
          '${kind == EntryKind.income ? 'Income' : 'Expense'} ${Money.format(amount)} · $wallet';
      _undone = false;
    });
    _recoveryTimer?.cancel();
    if (!_confirmReleaseDone) {
      _pendingCelebration = (amount, kind);
    } else {
      _celebrate(amount, kind);
    }
  }

  void _confirmKeyReleased() {
    _saveTrace.mark('key.release.complete');
    _confirmReleaseDone = true;
    final pending = _pendingCelebration;
    _pendingCelebration = null;
    if (mounted && pending != null) _celebrate(pending.$1, pending.$2);
  }

  int _burstSequence = 0;
  final _burst = ValueNotifier<(int, String, bool, int)?>(null);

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

  final _keyWidgets = <String, Widget>{};

  Widget _digitKey(String label) => _keyWidgets.putIfAbsent(
    label,
    () => _Key(
      label: label,
      press: () => _press(label),
      clear: label == 'backspace' ? () => _press('C') : null,
    ),
  );

  void _press(String key) {
    if (_saving || _reversing) {
      return;
    }
    ScaffoldMessenger.of(context).removeCurrentSnackBar();
    _recoveryTimer?.cancel();
    _recoveryVisible.value = false;
    setState(() {
      if (_committedInput != null) {
        _input.clear();
        _committedInput = null;
      }
      _previewFloor = null;
      _input.press(key);
      _error = _input.message;
    });
    unawaited(GameFeedback.play(_prefs, 'tap'));
  }

  void _celebrate(int amount, EntryKind kind) {
    _saveTrace.mark('burst.start');
    unawaited(GameFeedback.play(_prefs, kind.name));
    final income = kind == EntryKind.income;
    _burst.value = (
      ++_burstSequence,
      burstAmountLabel(amount, income: income),
      income,
      amount,
    );
  }

  Future<void> _save() async {
    if (_editing != null) return _saveEdit();
    if (_saving ||
        _reversing ||
        _committedInput != null ||
        _input.minor == null) {
      return;
    }
    final amount = _input.minor!;
    final previewAfterSave =
        (_kind == EntryKind.income ? _balance : _today) + amount;
    final wallet =
        widget.data.activeWallets.where((w) => w.id == _wallet).firstOrNull ??
        widget.data.activeWallets.firstOrNull;
    if (wallet == null) {
      setState(() => _error = 'Add a wallet first.');
      return;
    }
    _saveTrace.begin();
    _confirmReleaseDone = false;
    _previewFloor = previewAfterSave;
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
        _committedInput = _input.text;
        _previewFloor = previewAfterSave;
        _category = null;
        _wallet = wallet.id;
      });
      _saved(id, amount, kind, wallet.id);
    } catch (_) {
      _confirmReleaseDone = true;
      _pendingCelebration = null;
      _saveTrace.finish();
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

  Future<void> _openFinance() async {
    if (_saving || _reversing || _financeOpen || _detailsOpen || _walletOpen)
      return;
    setState(() => _financeOpen = true);
    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      showDragHandle: true,
      isDismissible: true,
      enableDrag: true,
      barrierColor: Colors.black.withValues(alpha: 0.42),
      sheetAnimationStyle: AppMotion.overlay(context, sheet: true),
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(32)),
      ),
      builder: (sheetContext) => DraggableScrollableSheet(
        initialChildSize: 0.68,
        minChildSize: 0.30,
        maxChildSize: 0.68,
        expand: false,
        shouldCloseOnMinExtent: true,
        builder: (sheetContext, scrollController) => ListView(
          controller: scrollController,
          key: const ValueKey('finance-sheet'),
          padding: const EdgeInsets.fromLTRB(24, 0, 24, 32),
          children: [
            Text(
              'Your money',
              style: Theme.of(sheetContext).textTheme.headlineSmall
                  ?.copyWith(fontWeight: FontWeight.w800),
            ),
            const SizedBox(height: 24),
            ListTile(
              leading: const Icon(Icons.bar_chart_rounded),
              title: const Text('Insights'),
              subtitle: const Text('Explore income and spending'),
              onTap: widget.onOpenInsights == null
                  ? null
                  : widget.onOpenInsights,
            ),
            const Divider(height: 32),
            const ListTile(
              leading: Icon(Icons.currency_exchange),
              title: Text('Currency'),
              subtitle: Text('PHP · More currencies planned'),
            ),
            const ListTile(
              leading: Icon(Icons.import_export),
              title: Text('Export and import'),
              subtitle: Text('Planned'),
            ),
            const ListTile(
              leading: Icon(Icons.computer_outlined),
              title: Text('PC sync'),
              subtitle: Text('Local Wi-Fi sync planned'),
            ),
          ],
        ),
      ),
    );
    if (!mounted) return;
    setState(() => _financeOpen = false);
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
                onSaved: (id, preset) async {
                  if (!mounted) {
                    return;
                  }
                  _saved(id, preset.amount, EntryKind.expense, preset.walletId);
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
    if (_editing != null ||
        _saving ||
        _reversing ||
        _kind != EntryKind.expense) {
      return;
    }
    _saveTrace.begin();
    _confirmReleaseDone = true;
    _pendingCelebration = null;
    setState(() {
      _saving = true;
      _savingPreset = true;
      _error = null;
    });
    try {
      final saved = await ref
          .read(presetRepositoryProvider)
          .useWithDetails(preset.id);
      if (mounted) {
        _saved(
          saved.id,
          saved.preset.amount,
          EntryKind.expense,
          saved.preset.walletId,
        );
      }
    } catch (_) {
      _saveTrace.finish();
      if (mounted) {
        setState(() => _error = 'Shortcut was not saved. Try again.');
      }
    } finally {
      if (mounted) {
        setState(() {
          _saving = false;
          _savingPreset = false;
        });
      }
    }
  }

  Future<void> _pickWallet() async {
    if (_saving || _reversing || _detailsOpen || _walletOpen || _financeOpen)
      return;
    final box = _walletAnchor.currentContext?.findRenderObject() as RenderBox?;
    if (box == null || !box.hasSize) return;
    final data = widget.data;
    final wallets = _editing == null
        ? data.activeWallets
        : data.wallets
              .where(
                (w) =>
                    w.archived == 0 || w.id == _wallet || w.id == _destination,
              )
              .toList();
    final anchor = box.localToGlobal(Offset.zero) & box.size;
    setState(() => _walletOpen = true);
    try {
      await showWalletPickerOverlay(
        context: _walletAnchor.currentContext ?? context,
        anchor: anchor,
        wallets: wallets,
        selectedId: _wallet,
        title: _kind == EntryKind.transfer ? 'From wallet' : 'Wallet',
        accent: Theme.of(_walletAnchor.currentContext ?? context)
            .colorScheme
            .primaryContainer,
        onSelected: (id) {
          if (!mounted) return;
          setState(() => _wallet = id);
          if (_editing == null)
            _remember(ref.read(preferencesRepositoryProvider).setWallet(id));
        },
      );
    } finally {
      if (mounted) setState(() => _walletOpen = false);
    }
  }

  Future<void> _pickDetails() async {
    if (_saving ||
        _reversing ||
        _detailsOpen ||
        _walletOpen ||
        _kind == EntryKind.transfer)
      return;
    final box = _tagAnchor.currentContext?.findRenderObject() as RenderBox?;
    if (box == null || !box.hasSize) return;
    final anchor = box.localToGlobal(Offset.zero) & box.size;
    setState(() => _detailsOpen = true);
    try {
      await showEntryDetailsOverlay(
        context: _tagAnchor.currentContext ?? context,
        anchor: anchor,
        data: widget.data,
        kind: _kind.name,
        category: _category,
        accent: Theme.of(_tagAnchor.currentContext ?? context)
            .colorScheme
            .primaryContainer,
        onCategory: (id) {
          if (mounted)
            setState(() {
              _category = id;
              _categoryChanged = true;
            });
        },
      );
    } finally {
      if (mounted) setState(() => _detailsOpen = false);
    }
  }

  void _showHistory(bool open, {bool reset = true}) {
    if (_saving || _reversing) return;
    if (open && _editing != null) return;
    if (open && !_historyOpen && reset) widget.onHistoryOpen?.call();
    setState(() => _historyOpen = open);
    _history.animateTo(
      open ? 1 : 0,
      duration: AppMotion.duration(
        context,
        open ? AppMotion.open : AppMotion.close,
      ),
      curve: open ? AppMotion.enter : Curves.linear,
    );
  }

  @override
  void dispose() {
    widget.editRequest?.removeListener(_receiveEdit);
    _recoveryTimer?.cancel();
    _saveTrace.finish();
    _recoveryVisible.dispose();
    _burst.dispose();
    _history.dispose();
    _entryScroll.dispose();
    super.dispose();
  }

  Widget _receipt() => Padding(
    padding: EdgeInsets.zero,
    child: Align(
      alignment: Alignment.centerRight,
      child: ValueListenableBuilder<bool>(
        valueListenable: _recoveryVisible,
        builder: (_, visible, child) => EntryIndicators(
          visible: visible && _lastId != null,
          collapse: true,
          child: child!,
        ),
        child: Row(
          key: const ValueKey('entry-recovery'),
          mainAxisSize: MainAxisSize.min,
          children: [
            IconButton.filledTonal(
              style: const ButtonStyle(animationDuration: Duration.zero),
              tooltip: 'Edit last entry',
              onPressed:
                  _lastId == null ||
                      _undone ||
                      (_saving && !_savingPreset) ||
                      _reversing
                  ? null
                  : () async {
                      try {
                        final snapshot = await ref
                            .read(ledgerRepositoryProvider)
                            .watch()
                            .first;
                        final entry = snapshot.entries
                            .where((e) => e.id == _lastId)
                            .firstOrNull;
                        if (!mounted) return;
                        if (entry == null) {
                          setState(
                            () => _error = 'This entry is no longer available.',
                          );
                        } else {
                          widget.editRequest?.value = KeypadEditRequest(
                            entry,
                            snapshot,
                          );
                        }
                      } catch (_) {
                        if (mounted)
                          setState(
                            () => _error =
                                'Could not open this entry. Try again.',
                          );
                      }
                    },
              icon: const Icon(Icons.edit_outlined, size: 20),
            ),
            const SizedBox(width: 8),
            IconButton.filledTonal(
              style: const ButtonStyle(animationDuration: Duration.zero),
              tooltip: _undone ? 'Redo' : 'Undo',
              onPressed: (_saving && !_savingPreset) || _reversing
                  ? null
                  : _reverse,
              icon: Icon(_undone ? Icons.redo : Icons.undo, size: 20),
            ),
          ],
        ),
      ),
    ),
  );

  Widget _historyContents(ColorScheme scheme, Color panel) =>
      TransactionSwipeSurface(
        color: panel,
        child: Material(
          type: MaterialType.transparency,
          child:
              widget.history ??
              const Center(child: Text('No transactions yet.')),
        ),
      );

  @override
  Widget build(BuildContext context) {
    final income = _kind == EntryKind.income;
    final brightness = Theme.of(context).brightness;
    final scheme = _modeSchemes.putIfAbsent((_kind, brightness), () {
      final dark = brightness == Brightness.dark;
      final accent = income
          ? (dark ? const Color(0xFF90D5AF) : const Color(0xFF28654B))
          : (dark ? const Color(0xFFFFA799) : const Color(0xFFA8473A));
      final tint = income
          ? (dark ? const Color(0xFF304137) : const Color(0xFFE1EDE3))
          : (dark ? const Color(0xFF493734) : const Color(0xFFF3E3DD));
      return ColorScheme.fromSeed(
        seedColor: accent,
        brightness: brightness,
      ).copyWith(
        primary: accent,
        primaryContainer: tint,
        secondaryContainer: tint,
        onPrimaryContainer: dark
            ? const Color(0xFFF2EAE3)
            : const Color(0xFF332C27),
        onSecondaryContainer: dark
            ? const Color(0xFFF2EAE3)
            : const Color(0xFF332C27),
        surface: dark ? const Color(0xFF23201E) : const Color(0xFFE9DED1),
        surfaceContainerLow: dark
            ? const Color(0xFF302B28)
            : const Color(0xFFEFE8DF),
        surfaceContainerHighest: dark
            ? const Color(0xFF3A3430)
            : const Color(0xFFE8DFD4),
        onSurface: dark ? const Color(0xFFF2EAE3) : const Color(0xFF332C27),
      );
    });
    final dark = scheme.brightness == Brightness.dark;
    final busy = _saving || _reversing;
    final emptyAmount = _committedInput != null || _input.text == '0';
    final prefs =
        ref.watch(preferencesProvider).asData?.value ?? const AppPreferences();
    final presets = income || _editing != null
        ? const <QuickExpensePreset>[]
        : ref.watch(presetsProvider).asData?.value ??
              const <QuickExpensePreset>[];
    final data = widget.data;
    final wallets = _editing == null
        ? data.activeWallets
        : data.wallets
              .where(
                (w) =>
                    data.activeWallets.any((active) => active.id == w.id) ||
                    w.id == _wallet ||
                    w.id == _destination,
              )
              .toList();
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
    final categoryName =
        (_editing == null ? data.activeCategories : data.categories)
            .where((c) => c.id == _category && c.kind == _kind.name)
            .firstOrNull
            ?.name;
    if (categoryName == null && _editing == null) _category = null;
    final now = DateTime.now();
    final day = DateTime(now.year, now.month, now.day);
    if (!identical(_summaryData, data) || _summaryDay != day) {
      _summaryData = data;
      _summaryDay = day;
      final walletIds = data.wallets.map((wallet) => wallet.id).toSet();
      final start = day.millisecondsSinceEpoch;
      final end = DateTime(
        now.year,
        now.month,
        now.day + 1,
      ).millisecondsSinceEpoch;
      var balance = 0;
      var today = 0;
      for (final entry in data.entries) {
        if (entry.kind == 'transfer' &&
            walletIds.contains(entry.destinationId)) {
          balance += entry.amount;
        }
        if (walletIds.contains(entry.walletId)) {
          balance += entry.kind == 'income' ? entry.amount : -entry.amount;
        }
        if (entry.kind == 'expense' &&
            entry.occurredAt >= start &&
            entry.occurredAt < end) {
          today += entry.amount;
        }
      }
      _balance = balance;
      _today = today;
    }
    final accent = scheme.primaryContainer;
    final panel = dark ? const Color(0xFF39312C) : const Color(0xFFF9F2E9);
    final keypadColor = scheme.surface;
    final summaryColor = scheme.primaryContainer;
    final currentTotal = income ? _balance : _today;
    final projectedAmount = _saving && !_savingPreset
        ? (_previewFloor ?? currentTotal)
        : _committedInput != null
        ? math.max(currentTotal, _previewFloor ?? currentTotal)
        : currentTotal + (_input.minor ?? 0);
    double shortcutHeight(double scale) =>
        (_editing != null && _kind == EntryKind.transfer
            ? 120
            : scale > 1.2
            ? 144
            : presets.any((preset) => preset.walletId != activeId)
            ? 112
            : 96) *
        math.min(scale, 1.8);
    Widget presetStrip(double scale) => SingleChildScrollView(
      scrollDirection: Axis.horizontal,
      child: Row(
        mainAxisSize: MainAxisSize.min,
        spacing: 8,
        children: [
          if (!income && _editing == null && presets.isEmpty)
            SizedBox.square(
              dimension: 64 * math.min(scale, 1.8),
              child: IconButton.filled(
                tooltip: 'Add expense shortcut',
                onPressed: busy ? null : _presets,
                icon: const Icon(Icons.bolt_rounded),
              ),
            ),
          for (final preset in presets)
            SizedBox(
              width: 88 * math.min(scale, 1.8),
              height: 112 * math.min(scale, 1.8),
              child: _PresetCircle(
                preset: preset,
                wallet:
                    data.wallets
                        .where((w) => w.id == preset.walletId)
                        .firstOrNull
                        ?.name ??
                    'Unavailable',
                showWallet: preset.walletId != activeId,
                color: scheme.secondaryContainer,
                onPressed: () => _usePreset(preset),
              ),
            ),
        ],
      ),
    );
    final entry = LayoutBuilder(
      builder: (context, constraints) {
        final scale = MediaQuery.textScalerOf(context).scale(14) / 14;
        final scroll = constraints.maxHeight < 650 || scale > 1.2;
        final height = scroll
            ? math.max(constraints.maxHeight, 740 * scale)
            : constraints.maxHeight;
        final walletControl = SizedBox.square(
          key: _walletAnchor,
          dimension: 64 * math.min(scale, 1.8),
          child: IconButton.filled(
            key: const ValueKey('wallet-selector'),
            tooltip: _editing != null && _kind == EntryKind.transfer
                ? 'From wallet: $walletName'
                : 'Choose wallet: $walletName',
            style: IconButton.styleFrom(
              backgroundColor: accent,
              foregroundColor: scheme.onSurface,
              shape: const CircleBorder(),
            ),
            onPressed: _pickWallet,
            icon: const Icon(
              Icons.account_balance_wallet_outlined,
              size: 25,
              key: ValueKey('current-wallet'),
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
            onPressed: _pickDetails,
            icon: const Icon(Icons.sell_outlined, size: 25),
          ),
        );
        final content = SizedBox(
          height: height,
          child: Column(
            children: [
              Expanded(
                flex: 51,
                child: GestureDetector(
                  behavior: HitTestBehavior.opaque,
                  onVerticalDragStart: busy || _editing != null
                      ? null
                      : (_) => _history.stop(),
                  onVerticalDragUpdate: busy || _editing != null
                      ? null
                      : (detail) {
                          _history.value =
                              (_history.value +
                                      detail.delta.dy /
                                          math.max(1.0, _panelTravel))
                                  .clamp(0.0, 1.0);
                        },
                  onVerticalDragCancel: busy || _editing != null
                      ? null
                      : () => _showHistory(_historyOpen),
                  onVerticalDragEnd: busy || _editing != null
                      ? null
                      : (detail) {
                          final velocity = detail.primaryVelocity ?? 0;
                          _showHistory(
                            velocity > 200 ||
                                (velocity >= -200 && _history.value > 0.5),
                          );
                        },
                  child: Semantics(
                    liveRegion: true,
                    label: _saving
                        ? 'Saving'
                        : _error ??
                              (_lastId == null ? '' : 'Saved $_lastLabel'),
                    child: AnimatedContainer(
                      duration: AppMotion.duration(
                        context,
                        const Duration(milliseconds: 260),
                      ),
                      curve: Curves.easeInOutCubic,
                      key: const ValueKey('entry-panel'),
                      decoration: BoxDecoration(
                        color: panel,
                        borderRadius: const BorderRadius.vertical(
                          bottom: Radius.circular(PullDownSurface.cornerRadius),
                        ),
                      ),
                      child: AnimatedBuilder(
                        animation: _history,
                        builder: (_, child) => Opacity(
                          key: const ValueKey('entry-reveal'),
                          opacity: (1 - _history.value / 0.5).clamp(0.0, 1.0),
                          child: Transform.translate(
                            offset: Offset(0, _panelTravel * _history.value),
                            child: child,
                          ),
                        ),
                        child: Stack(
                          children: [
                            Column(
                              children: [
                                Padding(
                                  padding: const EdgeInsets.fromLTRB(
                                    24,
                                    24,
                                    16,
                                    0,
                                  ),
                                  child: Row(
                                    children: [
                                      Expanded(
                                        child: ModeSummary(
                                          editing: _editing != null,
                                          onTap: busy
                                              ? null
                                              : _editing != null
                                              ? _cancelEditing
                                              : _openFinance,
                                          income: income,
                                          amount: projectedAmount,
                                          color: summaryColor,
                                          height: 68 * math.min(scale, 1.8),
                                        ),
                                      ),
                                      if (_editing == null)
                                        IconButton(
                                          key: const ValueKey(
                                            'toggle-entry-mode',
                                          ),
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
                                                  _previewFloor = null;
                                                }),
                                          icon: const Icon(
                                            Icons.swap_vert,
                                            size: 28,
                                          ),
                                        ),
                                    ],
                                  ),
                                ),
                                if (_editing != null)
                                  Padding(
                                    padding: const EdgeInsets.symmetric(
                                      horizontal: 24,
                                    ),
                                    child: Column(
                                      mainAxisSize: MainAxisSize.min,
                                      crossAxisAlignment:
                                          CrossAxisAlignment.stretch,
                                      children: [
                                        Wrap(
                                          alignment: WrapAlignment.end,
                                          crossAxisAlignment:
                                              WrapCrossAlignment.center,
                                          spacing: 4,
                                          children: [
                                            TextButton(
                                              key: const ValueKey(
                                                'keypad-edit-date',
                                              ),
                                              onPressed: busy
                                                  ? null
                                                  : () => _pickEditDate(
                                                      time: false,
                                                    ),
                                              child: Text(
                                                MaterialLocalizations.of(
                                                  context,
                                                ).formatMediumDate(_editDate!),
                                              ),
                                            ),
                                            TextButton(
                                              key: const ValueKey(
                                                'keypad-edit-time',
                                              ),
                                              onPressed: busy
                                                  ? null
                                                  : () => _pickEditDate(
                                                      time: true,
                                                    ),
                                              child: Text(
                                                TimeOfDay.fromDateTime(
                                                  _editDate!,
                                                ).format(context),
                                              ),
                                            ),
                                          ],
                                        ),
                                        if (_editPlan!.replacesBreakdown(
                                          kind: _kind,
                                          amount: _input.minor ?? 0,
                                          categoryChanged: _categoryChanged,
                                        ))
                                          const Text(
                                            'Saving combines the original item breakdown.',
                                            style: TextStyle(fontSize: 12),
                                          ),
                                      ],
                                    ),
                                  ),
                                const Expanded(child: SizedBox.shrink()),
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
                                  padding: const EdgeInsets.fromLTRB(
                                    24,
                                    0,
                                    24,
                                    0,
                                  ),
                                  child: SizedBox(
                                    height: shortcutHeight(scale),
                                    child: Row(
                                      children: [
                                        Expanded(
                                          child: AnimatedBuilder(
                                            animation: _history,
                                            child: _editing == null
                                                ? presetStrip(scale)
                                                : Column(
                                                    mainAxisSize:
                                                        MainAxisSize.min,
                                                    children: [
                                                      EditorPicker(
                                                        key: const ValueKey(
                                                          'keypad-edit-type',
                                                        ),
                                                        label: 'Type',
                                                        value: _kind.name,
                                                        enabled: !busy,
                                                        options: const [
                                                          EditorPickerOption(
                                                            'expense',
                                                            'Expense',
                                                            Icons
                                                                .north_east_rounded,
                                                          ),
                                                          EditorPickerOption(
                                                            'income',
                                                            'Income',
                                                            Icons
                                                                .south_west_rounded,
                                                          ),
                                                          EditorPickerOption(
                                                            'transfer',
                                                            'Transfer',
                                                            Icons
                                                                .swap_horiz_rounded,
                                                          ),
                                                        ],
                                                        onChanged: (value) {
                                                          final kind = EntryKind
                                                              .values
                                                              .byName(value);
                                                          if (kind == _kind)
                                                            return;
                                                          setState(() {
                                                            _kind = kind;
                                                            _category = null;
                                                            _categoryChanged =
                                                                true;
                                                          });
                                                        },
                                                      ),
                                                      if (_kind ==
                                                          EntryKind.transfer)
                                                        const SizedBox(
                                                          height: 4,
                                                        ),
                                                      if (_kind ==
                                                          EntryKind.transfer)
                                                        EditorPicker(
                                                          label: 'To wallet',
                                                          prefix: 'To',
                                                          value:
                                                              _destination ??
                                                              '',
                                                          enabled: !busy,
                                                          options: [
                                                            for (final w
                                                                in wallets.where(
                                                                  (w) =>
                                                                      w.id !=
                                                                      _wallet,
                                                                ))
                                                              EditorPickerOption(
                                                                w.id,
                                                                w.name,
                                                                Icons
                                                                    .account_balance_wallet_outlined,
                                                              ),
                                                          ],
                                                          onChanged: (id) =>
                                                              setState(
                                                                () =>
                                                                    _destination =
                                                                        id,
                                                              ),
                                                        ),
                                                    ],
                                                  ),
                                            builder: (_, child) => Visibility(
                                              visible: _history.value == 0,
                                              maintainState: true,
                                              maintainAnimation: true,
                                              maintainSize: true,
                                              child: child!,
                                            ),
                                          ),
                                        ),
                                        const SizedBox(width: 12),
                                        ValueListenableBuilder<bool>(
                                          valueListenable: _recoveryVisible,
                                          builder: (_, recovering, _) => Stack(
                                            alignment: Alignment.centerRight,
                                            children: [
                                              EntryIndicators(
                                                key: const ValueKey(
                                                  'entry-indicators',
                                                ),
                                                visible:
                                                    !recovering &&
                                                    _committedInput == null &&
                                                    _input.text != '0',
                                                child: scale > 1.2
                                                    ? Column(
                                                        mainAxisAlignment:
                                                            MainAxisAlignment
                                                                .center,
                                                        children: [
                                                          if (_kind !=
                                                              EntryKind
                                                                  .transfer)
                                                            tagControl,
                                                          walletControl,
                                                        ],
                                                      )
                                                    : Row(
                                                        mainAxisSize:
                                                            MainAxisSize.min,
                                                        children: [
                                                          walletControl,
                                                          const SizedBox(
                                                            width: 8,
                                                          ),
                                                          if (_kind !=
                                                              EntryKind
                                                                  .transfer)
                                                            tagControl,
                                                        ],
                                                      ),
                                              ),
                                              _receipt(),
                                            ],
                                          ),
                                        ),
                                      ],
                                    ),
                                  ),
                                ),
                                const SizedBox(height: 48),
                              ],
                            ),
                            Positioned.fill(
                              child: Padding(
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 28,
                                ),
                                child: Align(
                                  alignment: Alignment.centerRight,
                                  child: FittedBox(
                                    fit: BoxFit.scaleDown,
                                    child: VerticalModeTransition(
                                      income: income,
                                      revision: '${emptyAmount}:${_input.text}',
                                      child: AmountEditor(
                                        showSign: _kind != EntryKind.transfer,
                                        input: _input,
                                        empty: emptyAmount,
                                        income: income,
                                        active:
                                            !busy &&
                                            !_historyOpen &&
                                            !_detailsOpen &&
                                            !_walletOpen &&
                                            !_financeOpen,
                                      ),
                                    ),
                                  ),
                                ),
                              ),
                            ),
                            Positioned.fill(
                              key: const ValueKey('top-save-effect'),
                              child:
                                  ValueListenableBuilder<
                                    (int, String, bool, int)?
                                  >(
                                    valueListenable: _burst,
                                    builder: (context, event, _) =>
                                        event == null
                                        ? const SizedBox.shrink()
                                        : PixelBurst(
                                            onCompleted: _offerRecovery,
                                            key: ValueKey(event.$1),
                                            label: event.$2,
                                            income: event.$3,
                                            amount: event.$4,
                                            reducedMotion:
                                                MediaQuery.disableAnimationsOf(
                                                  context,
                                                ),
                                          ),
                                  ),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ),
                ),
              ),
              Expanded(
                flex: 49,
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
                                                  child: _digitKey(digit),
                                                ),
                                            ],
                                          ),
                                        ),
                                      Expanded(
                                        child: Row(
                                          children: [
                                            Expanded(
                                              flex: 2,
                                              child: _digitKey('0'),
                                            ),
                                            Expanded(child: _digitKey('.')),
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
                                      Expanded(child: _digitKey('backspace')),
                                      Expanded(
                                        flex: 3,
                                        child: Padding(
                                          padding: const EdgeInsets.all(4),
                                          child: ConfirmKey(
                                            label: _editing != null
                                                ? (_editPlan!.replacesBreakdown(
                                                        kind: _kind,
                                                        amount:
                                                            _input.minor ?? 0,
                                                        categoryChanged:
                                                            _categoryChanged,
                                                      )
                                                      ? 'Combine and save changes'
                                                      : 'Save changes')
                                                : 'Save ${_kind.name}',
                                            onReleaseComplete:
                                                _confirmKeyReleased,
                                            background:
                                                scheme.secondaryContainer,
                                            foreground: scheme.onSurface,
                                            saving: _saving && !_savingPreset,
                                            onPressed:
                                                (busy && !_savingPreset) ||
                                                    _committedInput != null ||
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
        return scroll
            ? SingleChildScrollView(controller: _entryScroll, child: content)
            : content;
      },
    );
    final themed = Theme(
      data: Theme.of(context).copyWith(colorScheme: scheme),
      child: AnnotatedRegion<SystemUiOverlayStyle>(
        value: SystemUiOverlayStyle(
          statusBarColor: Colors.transparent,
          systemStatusBarContrastEnforced: false,
          statusBarIconBrightness: dark ? Brightness.light : Brightness.dark,
          statusBarBrightness: dark ? Brightness.dark : Brightness.light,
        ),
        child: LayoutBuilder(
          builder: (context, viewport) {
            final top = MediaQuery.paddingOf(context).top;
            final scale = MediaQuery.textScalerOf(context).scale(14) / 14;
            final available = viewport.maxHeight - top;
            final scroll = available < 650 || scale > 1.2;
            final height = scroll
                ? math.max(available, 740 * scale)
                : available;
            final base = AnimatedContainer(
              duration: AppMotion.duration(
                context,
                const Duration(milliseconds: 260),
              ),
              curve: Curves.easeInOutCubic,
              key: const ValueKey('entry-background'),
              color: keypadColor,
              child: Stack(
                children: [
                  Positioned(
                    top: 0,
                    left: 0,
                    right: 0,
                    height: top,
                    child: AnimatedContainer(
                      duration: AppMotion.duration(
                        context,
                        const Duration(milliseconds: 260),
                      ),
                      curve: Curves.easeInOutCubic,
                      color: panel,
                    ),
                  ),
                  SafeArea(bottom: false, child: entry),
                ],
              ),
            );
            final history = _historyContents(scheme, panel);
            return AnimatedBuilder(
              animation: _entryScroll,
              builder: (_, _) {
                final closed =
                    top +
                    height * 0.51 -
                    (_entryScroll.hasClients ? _entryScroll.offset : 0);
                _panelTravel =
                    PullDownSurface.openExtent(viewport.maxHeight, closed) -
                    closed;
                return TweenAnimationBuilder<Color?>(
                  tween: ColorTween(end: panel),
                  duration: AppMotion.duration(
                    context,
                    const Duration(milliseconds: 260),
                  ),
                  curve: Curves.easeInOutCubic,
                  child: base,
                  builder: (_, surface, child) => PullDownSurface(
                    controller: _history,
                    closedExtent:
                        top +
                        height * 0.51 -
                        (_entryScroll.hasClients ? _entryScroll.offset : 0),
                    topInset: top,
                    color: surface!,
                    entry: child!,
                    history: history,
                    trailingPreview: income || _editing != null
                        ? null
                        : SizedBox(
                            height: shortcutHeight(scale),
                            child: Align(
                              alignment: Alignment.centerLeft,
                              child: Padding(
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 24,
                                ),
                                child: presetStrip(scale),
                              ),
                            ),
                          ),
                    expanded: _historyOpen,
                    enabled: !busy && _editing == null,
                    onSettle: _showHistory,
                  ),
                );
              },
            );
          },
        ),
      ),
    );
    return PopScope(
      canPop: _editing == null && !busy,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop && !busy && _editing != null) _cancelEditing();
      },
      child: themed,
    );
  }
}

class _Key extends StatelessWidget {
  const _Key({required this.label, required this.press, this.clear});
  final String label;
  final VoidCallback press;
  final VoidCallback? clear;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final color = label == 'backspace'
        ? scheme.secondaryContainer
        : scheme.surfaceContainerLow;
    return Padding(
      padding: const EdgeInsets.all(4),
      child: RepaintBoundary(
        key: ValueKey('paint-key-$label'),
        child: SoftKeySurface(
          buttonKey: ValueKey('key-$label'),
          background: color,
          foreground: scheme.onSurface,
          onPressed: press,
          onLongPress: clear,
          child: Semantics(
            label: label == 'backspace' ? 'Backspace; hold to clear' : label,
            excludeSemantics: true,
            child: label == 'backspace'
                ? const Icon(Icons.backspace_outlined, size: 26)
                : Text(label, style: AppTypography.keypad),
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
      child: _PresetFeedback(
        builder: (states) => OutlinedButton(
          statesController: states,
          key: ValueKey('direct-${preset.id}'),
          style:
              OutlinedButton.styleFrom(
                splashFactory: NoSplash.splashFactory,
                animationDuration: const Duration(milliseconds: 80),
                foregroundColor: Theme.of(context).colorScheme.onSurface,
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(16),
                ),
                padding: EdgeInsets.zero,
                side: BorderSide.none,
              ).copyWith(
                backgroundColor: WidgetStateProperty.resolveWith(
                  (values) => values.contains(WidgetState.pressed)
                      ? Theme.of(context).colorScheme.onSurface
                            .withValues(alpha: 0.07)
                      : Colors.transparent,
                ),
              ),
          onPressed: onPressed,
          child: Semantics(
            label: 'Record expense: $label',
            excludeSemantics: true,
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                SizedBox.square(
                  dimension:
                      72 *
                      math.min(
                        MediaQuery.textScalerOf(context).scale(14) / 14,
                        1.8,
                      ),
                  child: DecoratedBox(
                    key: ValueKey('preset-circle-${preset.id}'),
                    decoration: BoxDecoration(
                      color: color,
                      shape: BoxShape.circle,
                      border: Border.all(
                        color: Theme.of(context).colorScheme.primary
                            .withValues(alpha: 0.25),
                      ),
                    ),
                    child: Center(
                      child: Padding(
                        padding: const EdgeInsets.all(8),
                        child: FittedBox(
                          fit: BoxFit.scaleDown,
                          child: Text(
                            '−${preset.amount % 100 == 0 ? Money.format(preset.amount).replaceFirst(RegExp(r'\.00$'), '') : Money.format(preset.amount)}',
                            style: const TextStyle(
                              fontSize: 24,
                              fontWeight: FontWeight.w800,
                            ),
                          ),
                        ),
                      ),
                    ),
                  ),
                ),
                const SizedBox(height: 4),
                Text(
                  preset.name,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    fontSize: 14,
                    fontWeight: FontWeight.w600,
                    height: 1.1,
                  ),
                ),
                if (showWallet)
                  Text(
                    wallet,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(fontSize: 11, height: 1.1),
                  ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _PresetFeedback extends StatefulWidget {
  const _PresetFeedback({required this.builder});
  final Widget Function(WidgetStatesController) builder;
  @override
  State<_PresetFeedback> createState() => _PresetFeedbackState();
}

class _PresetFeedbackState extends State<_PresetFeedback> {
  final _states = WidgetStatesController();
  @override
  void dispose() {
    _states.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => Listener(
    onPointerDown: (_) => _states.update(WidgetState.pressed, true),
    onPointerUp: (_) => _states.update(WidgetState.pressed, false),
    onPointerCancel: (_) => _states.update(WidgetState.pressed, false),
    child: widget.builder(_states),
  );
}
