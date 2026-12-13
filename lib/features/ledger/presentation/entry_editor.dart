import 'package:material_ui/material_ui.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../app/motion.dart';
import '../../../app/providers.dart';
import '../../../core/money.dart';
import '../data/database.dart';
import '../data/ledger_repository.dart';
import '../domain/ledger.dart';
import '../domain/entry_edit_plan.dart';

Future<void> showEntryEditor(
  BuildContext context,
  LedgerSnapshot data, {
  Entry? entry,
}) => showModalBottomSheet<void>(
  context: context,
  routeSettings: const RouteSettings(name: 'entry-editor'),
  isScrollControlled: true,
  useSafeArea: true,
  isDismissible: false,
  enableDrag: false,
  showDragHandle: false,
  barrierColor: Colors.black.withValues(alpha: 0.42),
  sheetAnimationStyle: AppMotion.overlay(context, sheet: true),
  constraints: const BoxConstraints(maxWidth: 640),
  shape: const RoundedRectangleBorder(
    borderRadius: BorderRadius.vertical(top: Radius.circular(32)),
  ),
  clipBehavior: Clip.antiAlias,
  builder: (context) => AnimatedPadding(
    padding: EdgeInsets.only(bottom: MediaQuery.viewInsetsOf(context).bottom),
    duration: AppMotion.duration(context, AppMotion.touch),
    child: FractionallySizedBox(
      heightFactor: 0.88,
      child: EntryEditor(data: data, entry: entry),
    ),
  ),
);

class EntryEditor extends ConsumerStatefulWidget {
  const EntryEditor({super.key, required this.data, this.entry});
  final Entry? entry;
  final LedgerSnapshot data;
  @override
  ConsumerState<EntryEditor> createState() => _EntryEditorState();
}

class _EntryEditorState extends ConsumerState<EntryEditor> {
  static const _keep = '__keep_existing__';
  final _title = TextEditingController(), _amount = TextEditingController();
  late final EntryEditPlan _plan;
  EntryKind _kind = EntryKind.expense;
  String _wallet = '', _destination = '', _category = '';
  DateTime _date = DateTime.now();
  bool _saving = false, _dirty = false, _closing = false;
  String? _error;
  String _lastTitle = '', _lastAmount = '';

  @override
  void initState() {
    super.initState();
    final e = widget.entry;
    _wallet = e?.walletId ?? widget.data.activeWallets.firstOrNull?.id ?? '';
    _destination =
        e?.destinationId ??
        widget.data.activeWallets
            .where((w) => w.id != _wallet)
            .firstOrNull
            ?.id ??
        '';
    final items = widget.data.items
        .where((i) => i.entryId == e?.id)
        .map(
          (i) => SplitItem(
            name: i.name,
            amount: i.amount,
            categoryId: i.categoryId,
          ),
        )
        .toList();
    _plan = EntryEditPlan(
      originalKind: e == null ? null : EntryKind.values.byName(e.kind),
      originalAmount: e?.amount,
      originalTitle: e?.title,
      originalItems: items,
    );
    if (e != null) {
      _kind = EntryKind.values.byName(e.kind);
      _title.text = e.title;
      _amount.text = e.amount % 100 == 0
          ? '${e.amount ~/ 100}'
          : '${e.amount ~/ 100}.${(e.amount % 100).toString().padLeft(2, '0')}';
      _date = DateTime.fromMillisecondsSinceEpoch(e.occurredAt);
      _category = _plan.hasBreakdown
          ? _keep
          : items.firstOrNull?.categoryId ?? '';
    }
    _lastTitle = _title.text;
    _lastAmount = _amount.text;
    _title.addListener(_changed);
    _amount.addListener(_changed);
  }

  void _changed() {
    final amountChanged = _amount.text != _lastAmount;
    if (_title.text == _lastTitle && !amountChanged) return;
    _lastTitle = _title.text;
    _lastAmount = _amount.text;
    if (!mounted) return;
    // TextField owns its typing/caret paint. Rebuild the panel only when its
    // navigation protection or legacy-combination action actually changes.
    if (!_dirty || (_plan.hasBreakdown && amountChanged)) {
      setState(() => _dirty = true);
    }
  }

  @override
  void dispose() {
    _title.dispose();
    _amount.dispose();
    super.dispose();
  }

  int? get _parsedAmount {
    try {
      return Money.parse(_amount.text);
    } on FormatException {
      return null;
    }
  }

  bool get _combining => _plan.replacesBreakdown(
    kind: _kind,
    amount: _parsedAmount ?? widget.entry?.amount ?? 0,
    categoryChanged: _category != _keep,
  );
  Future<void> _close() async {
    if (_saving || _closing) return;
    _closing = true;
    try {
      if (_dirty) {
        final discard = await showDialog<bool>(
          context: context,
          animationStyle: AppMotion.overlay(context),
          builder: (c) => AlertDialog(
            title: const Text('Discard changes?'),
            content: const Text('Your saved transaction will stay as it was.'),
            actions: [
              TextButton(
                onPressed: () => Navigator.pop(c, false),
                child: const Text('Keep editing'),
              ),
              FilledButton(
                onPressed: () => Navigator.pop(c, true),
                child: const Text('Discard'),
              ),
            ],
          ),
        );
        if (discard != true || !mounted) return;
      }
      if (mounted) {
        setState(() => _dirty = false);
        Navigator.pop(context);
      }
    } finally {
      _closing = false;
    }
  }

  Future<void> _save() async {
    if (_saving) return;
    setState(() {
      _saving = true;
      _error = null;
    });
    try {
      final draft = _plan.draft(
        kind: _kind,
        walletId: _wallet,
        destinationId: _destination,
        amount: Money.parse(_amount.text),
        title: _title.text,
        date: _date,
        categoryId: _category == _keep
            ? _plan.commonCategory
            : _category.isEmpty
            ? null
            : _category,
        categoryChanged: _category != _keep,
      );
      final repository = ref.read(ledgerRepositoryProvider);
      if (widget.entry == null) {
        await repository.create(draft);
      } else {
        await repository.update(widget.entry!.id, draft);
      }
      if (mounted) {
        setState(() {
          _dirty = false;
          _saving = false;
        });
        Navigator.pop(context);
      }
    } on FormatException catch (e) {
      if (mounted) setState(() => _error = e.message);
    } on ArgumentError catch (e) {
      if (mounted) setState(() => _error = e.message.toString());
    } catch (_) {
      if (mounted)
        setState(
          () => _error =
              'Could not save. Your changes are still here; please try again.',
        );
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  Future<void> _pickDate() async {
    final date = await showDatePicker(
      context: context,
      initialDate: _date,
      firstDate: DateTime(_date.year < 2000 ? _date.year : 2000),
      lastDate: DateTime(_date.year > 2100 ? _date.year : 2100, 12, 31),
    );
    if (date != null && mounted)
      setState(() {
        _date = DateTime(
          date.year,
          date.month,
          date.day,
          _date.hour,
          _date.minute,
          _date.second,
          _date.millisecond,
          _date.microsecond,
        );
        _dirty = true;
      });
  }

  Future<void> _pickTime() async {
    final time = await showTimePicker(
      context: context,
      initialTime: TimeOfDay.fromDateTime(_date),
    );
    if (time != null && mounted)
      setState(() {
        _date = DateTime(
          _date.year,
          _date.month,
          _date.day,
          time.hour,
          time.minute,
        );
        _dirty = true;
      });
  }

  Widget _walletPicker({bool destination = false}) {
    final value = destination ? _destination : _wallet;
    return DropdownButtonFormField<String>(
      key: ValueKey(destination ? 'entry-destination' : 'entry-wallet'),
      initialValue: value.isEmpty ? null : value,
      isExpanded: true,
      decoration: InputDecoration(
        labelText: destination
            ? 'To wallet'
            : _kind == EntryKind.transfer
            ? 'From wallet'
            : 'Wallet',
        prefixIcon: const Icon(Icons.account_balance_wallet_outlined),
      ),
      items: widget.data.wallets
          .where(
            (w) => w.archived == 0 || w.id == _wallet || w.id == _destination,
          )
          .map(
            (w) => DropdownMenuItem(
              value: w.id,
              child: Text(w.name, maxLines: 1, overflow: TextOverflow.ellipsis),
            ),
          )
          .toList(),
      onChanged: _saving
          ? null
          : (v) => setState(() {
              if (destination) {
                _destination = v!;
              } else {
                _wallet = v!;
              }
              _dirty = true;
            }),
    );
  }

  Widget _categoryPicker() => DropdownButtonFormField<String>(
    key: ValueKey('category-${_kind.name}-$_category'),
    initialValue: _category,
    isExpanded: true,
    decoration: const InputDecoration(
      labelText: 'Category (optional)',
      prefixIcon: Icon(Icons.sell_outlined),
    ),
    items: [
      if (_plan.hasBreakdown && _kind == _plan.originalKind)
        DropdownMenuItem(
          value: _keep,
          child: Text(
            !_combining
                ? 'Keep existing categories'
                : _plan.commonCategory == null
                ? 'No category after combining'
                : 'Keep ${widget.data.categories.where((c) => c.id == _plan.commonCategory).firstOrNull?.name ?? 'existing category'}',
          ),
        ),
      const DropdownMenuItem(value: '', child: Text('No category')),
      ...widget.data.categories
          .where(
            (c) =>
                c.kind == _kind.name && (c.archived == 0 || c.id == _category),
          )
          .map(
            (c) => DropdownMenuItem(
              value: c.id,
              child: Text(c.name, maxLines: 1, overflow: TextOverflow.ellipsis),
            ),
          ),
    ],
    onChanged: _saving
        ? null
        : (v) => setState(() {
            _category = v!;
            _dirty = true;
          }),
  );
  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    final dark = colors.brightness == Brightness.dark;
    final amountColor = _kind == EntryKind.expense
        ? (dark ? const Color(0xFFE8A398) : const Color(0xFF9B493F))
        : _kind == EntryKind.income
        ? (dark ? const Color(0xFF9CCFB0) : const Color(0xFF28654B))
        : colors.onSurface;
    return PopScope(
      canPop: !_saving && !_dirty,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop && !_saving) _close();
      },
      child: Column(
        key: const ValueKey('entry-editor-sheet'),
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(24, 16, 12, 8),
            child: Row(
              children: [
                Expanded(
                  child: Text(
                    widget.entry == null
                        ? 'New transaction'
                        : 'Edit transaction',
                    style: const TextStyle(
                      fontSize: 24,
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                ),
                IconButton(
                  tooltip: 'Close editor',
                  onPressed: _saving ? null : _close,
                  icon: const Icon(Icons.close),
                ),
              ],
            ),
          ),
          Expanded(
            child: AbsorbPointer(
              absorbing: _saving,
              child: ListView(
                key: const ValueKey('entry-editor-fields'),
                padding: const EdgeInsets.fromLTRB(24, 8, 24, 24),
                children: [
                  Wrap(
                    spacing: 8,
                    runSpacing: 8,
                    children: [
                      for (final kind in EntryKind.values)
                        ChoiceChip(
                          label: Text(switch (kind) {
                            EntryKind.expense => 'Expense',
                            EntryKind.income => 'Income',
                            EntryKind.transfer => 'Transfer',
                          }),
                          selected: _kind == kind,
                          onSelected: _saving
                              ? null
                              : (selected) {
                                  if (selected && kind != _kind)
                                    setState(() {
                                      _kind = kind;
                                      _category = '';
                                      _dirty = true;
                                    });
                                },
                        ),
                    ],
                  ),
                  const SizedBox(height: 20),
                  TextField(
                    key: const ValueKey('entry-amount'),
                    controller: _amount,
                    style: TextStyle(
                      fontSize: 40,
                      height: 1.2,
                      fontWeight: FontWeight.w800,
                      color: amountColor,
                    ),
                    keyboardType: const TextInputType.numberWithOptions(
                      decimal: true,
                    ),
                    inputFormatters: [
                      TextInputFormatter.withFunction(
                        (oldValue, newValue) =>
                            RegExp(r'^\d*(\.\d{0,2})?$').hasMatch(newValue.text)
                            ? newValue
                            : oldValue,
                      ),
                    ],
                    decoration: InputDecoration(
                      labelText: 'Amount',
                      labelStyle: TextStyle(
                        fontSize: 14,
                        color: colors.onSurfaceVariant,
                      ),
                      hintText: '0',
                      prefixText: '₱ ',
                      prefixStyle: TextStyle(
                        fontSize: 26,
                        fontWeight: FontWeight.w700,
                        color: amountColor,
                      ),
                      filled: false,
                      border: InputBorder.none,
                      enabledBorder: InputBorder.none,
                      focusedBorder: InputBorder.none,
                      contentPadding: const EdgeInsets.symmetric(vertical: 8),
                    ),
                  ),
                  const SizedBox(height: 20),
                  TextField(
                    key: const ValueKey('entry-title'),
                    controller: _title,
                    maxLength: 120,
                    textCapitalization: TextCapitalization.sentences,
                    decoration: const InputDecoration(
                      labelText: 'Note (optional)',
                      hintText: 'What was it for?',
                      prefixIcon: Icon(Icons.notes_rounded),
                    ),
                  ),
                  const SizedBox(height: 12),
                  _walletPicker(),
                  if (_kind == EntryKind.transfer) ...[
                    const SizedBox(height: 12),
                    _walletPicker(destination: true),
                  ] else ...[
                    const SizedBox(height: 12),
                    _categoryPicker(),
                  ],
                  const SizedBox(height: 16),
                  Wrap(
                    spacing: 12,
                    runSpacing: 8,
                    children: [
                      OutlinedButton.icon(
                        onPressed: _pickDate,
                        icon: const Icon(
                          Icons.calendar_today_outlined,
                          size: 18,
                        ),
                        label: Text(
                          '${_date.day}/${_date.month}/${_date.year}',
                        ),
                      ),
                      OutlinedButton.icon(
                        onPressed: _pickTime,
                        icon: const Icon(Icons.schedule_outlined, size: 18),
                        label: Text(
                          '${_date.hour.toString().padLeft(2, '0')}:${_date.minute.toString().padLeft(2, '0')}',
                        ),
                      ),
                    ],
                  ),
                  if (_plan.hasBreakdown)
                    Padding(
                      padding: const EdgeInsets.only(top: 16),
                      child: Text(
                        _combining
                            ? 'Combining replaces the old item names and category breakdown with one total and the category selected above.'
                            : 'This older entry has an item breakdown. It will be kept when changing only the note, wallet or date.',
                        style: TextStyle(
                          fontSize: 13,
                          color: _combining
                              ? colors.error
                              : colors.onSurfaceVariant,
                        ),
                      ),
                    ),
                ],
              ),
            ),
          ),
          SafeArea(
            top: false,
            child: Padding(
              padding: const EdgeInsets.fromLTRB(24, 12, 24, 16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                mainAxisSize: MainAxisSize.min,
                children: [
                  if (_error != null)
                    Padding(
                      padding: const EdgeInsets.only(bottom: 12),
                      child: Semantics(
                        liveRegion: true,
                        child: Text(
                          _error!,
                          style: TextStyle(color: colors.error),
                        ),
                      ),
                    ),
                  FilledButton(
                    key: const ValueKey('entry-save'),
                    onPressed: _saving ? null : _save,
                    child: Text(
                      _saving
                          ? 'Saving…'
                          : _combining
                          ? 'Combine & save'
                          : widget.entry == null
                          ? 'Save transaction'
                          : 'Save changes',
                    ),
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}
