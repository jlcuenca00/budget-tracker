import 'package:material_ui/material_ui.dart';

import '../../../app/motion.dart';

import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../app/providers.dart';
import '../../../core/money.dart';
import '../data/ledger_repository.dart';
import '../data/database.dart';
import '../domain/ledger.dart';

Future<void> showEntryEditor(
  BuildContext context,
  LedgerSnapshot data, {
  Entry? entry,
}) => showDialog<void>(
  context: context,
  animationStyle: AppMotion.overlay(context),
  barrierDismissible: false,
  builder: (_) => EntryEditor(data: data, entry: entry),
);

class EntryEditor extends ConsumerStatefulWidget {
  const EntryEditor({super.key, required this.data, this.entry});
  final Entry? entry;
  final LedgerSnapshot data;
  @override
  ConsumerState<EntryEditor> createState() => _EntryEditorState();
}

class _ItemInput {
  final name = TextEditingController();
  final amount = TextEditingController();
  String category = '';
  void dispose() {
    name.dispose();
    amount.dispose();
  }
}

class _EntryEditorState extends ConsumerState<EntryEditor> {
  final _title = TextEditingController();
  final _amount = TextEditingController();
  final _items = <_ItemInput>[];
  EntryKind _kind = EntryKind.expense;
  String _wallet = 'cash';
  String _destination = 'gcash';
  String _category = '';
  DateTime _date = DateTime.now();
  bool _itemized = false;
  bool _saving = false;
  String? _error;

  @override
  void initState() {
    super.initState();
    final entry = widget.entry;
    _wallet =
        entry?.walletId ?? widget.data.activeWallets.firstOrNull?.id ?? '';
    _destination =
        entry?.destinationId ??
        widget.data.activeWallets
            .where((w) => w.id != _wallet)
            .firstOrNull
            ?.id ??
        '';
    if (entry != null) {
      _kind = EntryKind.values.firstWhere((k) => k.name == entry.kind);
      _title.text = entry.title;
      _amount.text =
          '${entry.amount ~/ 100}.${(entry.amount % 100).toString().padLeft(2, '0')}';
      _date = DateTime.fromMillisecondsSinceEpoch(entry.occurredAt);
      final items = widget.data.items
          .where((i) => i.entryId == entry.id)
          .toList();
      _category = items.firstOrNull?.categoryId ?? '';
      _itemized =
          items.length > 1 ||
          (items.isNotEmpty && items.first.name != entry.title);
      for (final item in items) {
        _items.add(
          _ItemInput()
            ..name.text = item.name
            ..amount.text =
                '${item.amount ~/ 100}.${(item.amount % 100).toString().padLeft(2, '0')}'
            ..category = item.categoryId ?? '',
        );
      }
    }
  }

  @override
  void dispose() {
    _title.dispose();
    _amount.dispose();
    for (final item in _items) {
      item.dispose();
    }
    super.dispose();
  }

  Future<void> _save() async {
    if (_saving) return;
    setState(() {
      _error = null;
      _saving = true;
    });
    try {
      final split = _kind == EntryKind.transfer
          ? <SplitItem>[]
          : _itemized
          ? _items
                .map(
                  (i) => SplitItem(
                    name: i.name.text,
                    amount: Money.parse(i.amount.text),
                    categoryId: i.category.isEmpty ? null : i.category,
                  ),
                )
                .toList()
          : [
              SplitItem(
                name: _title.text.trim().isEmpty ? _kind.name : _title.text,
                amount: Money.parse(_amount.text),
                categoryId: _category.isEmpty ? null : _category,
              ),
            ];
      final amount = _itemized && _kind != EntryKind.transfer
          ? split.fold<int>(0, (sum, i) => sum + i.amount)
          : Money.parse(_amount.text);
      final draft = EntryDraft(
        kind: _kind,
        walletId: _wallet,
        destinationId: _kind == EntryKind.transfer ? _destination : null,
        amount: amount,
        title: _title.text.trim().isEmpty ? _kind.name : _title.text,
        occurredAt: _date,
        items: split,
      );
      final repository = ref.read(ledgerRepositoryProvider);
      if (widget.entry == null) {
        await repository.create(draft);
      } else {
        await repository.update(widget.entry!.id, draft);
      }
      if (mounted) {
        setState(() => _saving = false);
        Navigator.pop(context);
      }
    } on FormatException catch (e) {
      if (mounted) setState(() => _error = e.message);
    } on ArgumentError catch (e) {
      if (mounted) setState(() => _error = e.message.toString());
    } catch (_) {
      if (mounted) {
        setState(
          () => _error =
              'Could not save. Your entry is still here; please try again.',
        );
      }
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  Widget _categories(String value, ValueChanged<String?> onChanged) =>
      DropdownButtonFormField<String>(
        key: ValueKey('category-${_kind.name}-$value'),
        initialValue: value,
        isExpanded: true,
        decoration: const InputDecoration(labelText: 'Category (optional)'),
        items: [
          const DropdownMenuItem(value: '', child: Text('No category')),
          ...widget.data.categories
              .where(
                (c) =>
                    c.kind == _kind.name && (c.archived == 0 || c.id == value),
              )
              .map((c) => DropdownMenuItem(value: c.id, child: Text(c.name))),
        ],
        onChanged: onChanged,
      );

  @override
  Widget build(BuildContext context) => PopScope(
    canPop: !_saving,
    child: Dialog(
      insetPadding: const EdgeInsets.all(16),
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 520),
        child: AbsorbPointer(
          absorbing: _saving,
          child: SingleChildScrollView(
            padding: const EdgeInsets.all(24),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Row(
                  children: [
                    Expanded(
                      child: Text(
                        widget.entry == null
                            ? 'Add transaction'
                            : 'Edit transaction',
                        style: TextStyle(
                          fontSize: 24,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ),
                    IconButton(
                      tooltip: 'Close',
                      onPressed: _saving ? null : () => Navigator.pop(context),
                      icon: const Icon(Icons.close),
                    ),
                  ],
                ),
                const SizedBox(height: 20),
                SegmentedButton<EntryKind>(
                  segments: EntryKind.values
                      .map(
                        (k) => ButtonSegment(
                          value: k,
                          label: Text(switch (k) {
                            EntryKind.expense => 'Expense',
                            EntryKind.income => 'Income',
                            EntryKind.transfer => 'Transfer',
                          }),
                        ),
                      )
                      .toList(),
                  selected: {_kind},
                  onSelectionChanged: _saving
                      ? null
                      : (value) => setState(() {
                          _kind = value.first;
                          _itemized = false;
                          _category = '';
                          for (final item in _items) {
                            item.category = '';
                          }
                        }),
                ),
                const SizedBox(height: 20),
                TextField(
                  key: const ValueKey('entry-title'),
                  controller: _title,
                  maxLength: 120,
                  textCapitalization: TextCapitalization.sentences,
                  decoration: const InputDecoration(
                    labelText: 'Title (optional)',
                    hintText: 'What was it for?',
                  ),
                ),
                const SizedBox(height: 12),
                if (!_itemized || _kind == EntryKind.transfer) ...[
                  TextField(
                    key: const ValueKey('entry-amount'),
                    controller: _amount,
                    keyboardType: const TextInputType.numberWithOptions(
                      decimal: true,
                    ),
                    decoration: const InputDecoration(
                      labelText: 'Amount',
                      prefixText: '₱ ',
                    ),
                  ),
                  const SizedBox(height: 16),
                ],
                DropdownButtonFormField<String>(
                  initialValue: _wallet,
                  decoration: InputDecoration(
                    labelText: _kind == EntryKind.transfer
                        ? 'From wallet'
                        : 'Wallet',
                  ),
                  items: widget.data.wallets
                      .where(
                        (w) =>
                            w.archived == 0 ||
                            w.id == _wallet ||
                            w.id == _destination,
                      )
                      .map(
                        (w) =>
                            DropdownMenuItem(value: w.id, child: Text(w.name)),
                      )
                      .toList(),
                  onChanged: (v) => setState(() => _wallet = v!),
                ),
                const SizedBox(height: 16),
                if (_kind == EntryKind.transfer)
                  DropdownButtonFormField<String>(
                    initialValue: _destination,
                    decoration: const InputDecoration(labelText: 'To wallet'),
                    items: widget.data.wallets
                        .where(
                          (w) =>
                              w.archived == 0 ||
                              w.id == _wallet ||
                              w.id == _destination,
                        )
                        .map(
                          (w) => DropdownMenuItem(
                            value: w.id,
                            child: Text(w.name),
                          ),
                        )
                        .toList(),
                    onChanged: (v) => setState(() => _destination = v!),
                  ),
                if (_kind != EntryKind.transfer) ...[
                  if (!_itemized)
                    _categories(
                      _category,
                      (v) => setState(() => _category = v!),
                    ),
                  SwitchListTile(
                    contentPadding: EdgeInsets.zero,
                    title: const Text('Itemize transaction'),
                    subtitle: const Text('Give each item its own category'),
                    value: _itemized,
                    onChanged: (v) => setState(() {
                      _itemized = v;
                      if (_items.isEmpty) {
                        _items.add(
                          _ItemInput()
                            ..name.text = _title.text.trim().isEmpty
                                ? _kind.name
                                : _title.text
                            ..amount.text = _amount.text
                            ..category = _category,
                        );
                      }
                    }),
                  ),
                  if (_itemized) ...[
                    for (var index = 0; index < _items.length; index++)
                      Padding(
                        padding: const EdgeInsets.only(bottom: 16),
                        child: Column(
                          children: [
                            Row(
                              children: [
                                Expanded(
                                  child: TextField(
                                    controller: _items[index].name,
                                    decoration: InputDecoration(
                                      labelText: 'Item ${index + 1}',
                                    ),
                                  ),
                                ),
                                const SizedBox(width: 8),
                                IconButton(
                                  tooltip: 'Remove item',
                                  onPressed: _items.length == 1
                                      ? null
                                      : () => setState(
                                          () =>
                                              _items.removeAt(index).dispose(),
                                        ),
                                  icon: const Icon(Icons.remove_circle_outline),
                                ),
                              ],
                            ),
                            const SizedBox(height: 8),
                            TextField(
                              controller: _items[index].amount,
                              keyboardType:
                                  const TextInputType.numberWithOptions(
                                    decimal: true,
                                  ),
                              decoration: const InputDecoration(
                                labelText: 'Item amount',
                                prefixText: '₱ ',
                              ),
                            ),
                            const SizedBox(height: 8),
                            _categories(
                              _items[index].category,
                              (v) =>
                                  setState(() => _items[index].category = v!),
                            ),
                          ],
                        ),
                      ),
                    TextButton.icon(
                      onPressed: () => setState(
                        () => _items.add(_ItemInput()..category = _category),
                      ),
                      icon: const Icon(Icons.add),
                      label: const Text('Add item'),
                    ),
                    const Text(
                      'The transaction total is the sum of its items.',
                    ),
                  ],
                ],
                const SizedBox(height: 12),
                OutlinedButton.icon(
                  icon: const Icon(Icons.calendar_today_outlined, size: 18),
                  label: Text('${_date.day}/${_date.month}/${_date.year}'),
                  onPressed: () async {
                    final date = await showDatePicker(
                      context: context,
                      initialDate: _date,
                      firstDate: DateTime(2000),
                      lastDate: DateTime(2100),
                    );
                    if (date != null && mounted) setState(() => _date = date);
                  },
                ),
                if (_error != null)
                  Padding(
                    padding: const EdgeInsets.symmetric(vertical: 12),
                    child: Text(
                      _error!,
                      style: TextStyle(
                        color: Theme.of(context).colorScheme.error,
                      ),
                    ),
                  ),
                const SizedBox(height: 16),
                FilledButton(
                  onPressed: _saving ? null : _save,
                  child: Text(_saving ? 'Saving…' : 'Save transaction'),
                ),
              ],
            ),
          ),
        ),
      ),
    ),
  );
}
