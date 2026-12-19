import '../../../app/currency_scope.dart';

import 'package:material_ui/material_ui.dart';

import '../../../app/motion.dart';

import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../app/providers.dart';

Future<void> showListManager(
  BuildContext context, {
  required bool wallets,
  String initialKind = 'expense',
}) => showModalBottomSheet<void>(
  context: context,
  sheetAnimationStyle: AppMotion.overlay(context, sheet: true),
  isScrollControlled: true,
  useSafeArea: true,
  builder: (_) => FractionallySizedBox(
    heightFactor: 0.9,
    child: _ListManager(wallets: wallets, initialKind: initialKind),
  ),
);

class _ListManager extends ConsumerStatefulWidget {
  const _ListManager({required this.wallets, required this.initialKind});
  final String initialKind;
  final bool wallets;
  @override
  ConsumerState<_ListManager> createState() => _ListManagerState();
}

class _ListManagerState extends ConsumerState<_ListManager> {
  bool _removed = false;
  late String _kind = widget.initialKind;
  Future<void> _archive(String id) async {
    try {
      if (widget.wallets) {
        await ref
            .read(listsRepositoryProvider)
            .setWalletArchived(id, !_removed);
      } else {
        await ref
            .read(listsRepositoryProvider)
            .setCategoryArchived(id, !_removed);
      }
    } catch (error) {
      if (!mounted) return;
      final text = error is ArgumentError
          ? error.message.toString()
          : 'Could not update this list. Please try again.';
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(text)));
    }
  }

  Future<void> _rename({String? id, String name = ''}) => showDialog<void>(
    context: context,
    animationStyle: AppMotion.overlay(context),
    barrierDismissible: false,
    builder: (_) => _NameEditor(
      title:
          '${id == null ? 'Add' : 'Rename'} ${widget.wallets ? 'wallet' : 'category'}',
      initial: name,
      save: (value) => widget.wallets
          ? ref.read(listsRepositoryProvider).saveWallet(value, id: id)
          : ref
                .read(listsRepositoryProvider)
                .saveCategory(value, _kind, id: id),
    ),
  );
  @override
  Widget build(BuildContext context) => Column(
    children: [
      Padding(
        padding: const EdgeInsets.fromLTRB(20, 12, 8, 0),
        child: Row(
          children: [
            Expanded(
              child: Text(
                widget.wallets ? 'Wallets' : 'Categories',
                style: const TextStyle(
                  fontSize: 24,
                  fontWeight: FontWeight.w700,
                ),
              ),
            ),
            IconButton(
              tooltip: 'Close list editor',
              onPressed: () => Navigator.pop(context),
              icon: const Icon(Icons.close),
            ),
          ],
        ),
      ),
      if (!widget.wallets)
        SegmentedButton<String>(
          segments: const [
            ButtonSegment(value: 'expense', label: Text('Expense')),
            ButtonSegment(value: 'income', label: Text('Income')),
          ],
          selected: {_kind},
          onSelectionChanged: (value) => setState(() => _kind = value.first),
        ),
      SwitchListTile(
        title: const Text('Show hidden'),
        value: _removed,
        onChanged: (value) => setState(() => _removed = value),
      ),
      Expanded(
        child: ref
            .watch(ledgerProvider)
            .when(
              loading: () => const Center(child: CircularProgressIndicator()),
              error: (_, _) => Center(
                child: TextButton(
                  onPressed: () => ref.invalidate(ledgerProvider),
                  child: const Text('Retry'),
                ),
              ),
              data: (data) {
                final rows = widget.wallets
                    ? data.wallets
                          .where((w) => w.archived == (_removed ? 1 : 0))
                          .map(
                            (w) => (
                              w.id,
                              w.name,
                              CurrencyScope.of(context)
                                  .format(data.balance(w.id)),
                            ),
                          )
                          .toList()
                    : data.categories
                          .where(
                            (c) =>
                                c.archived == (_removed ? 1 : 0) &&
                                c.kind == _kind,
                          )
                          .map((c) => (c.id, c.name, c.kind))
                          .toList();
                return ListView(
                  padding: const EdgeInsets.all(12),
                  children: [
                    if (rows.isEmpty)
                      const Padding(
                        padding: EdgeInsets.all(20),
                        child: Text('Nothing here yet.'),
                      ),
                    for (final row in rows)
                      ListTile(
                        title: Text(row.$2),
                        subtitle: Text(row.$3),
                        trailing: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            IconButton(
                              tooltip: 'Rename ${row.$2}',
                              icon: const Icon(Icons.edit_outlined),
                              onPressed: () =>
                                  _rename(id: row.$1, name: row.$2),
                            ),
                            const SizedBox(width: 12),
                            IconButton(
                              tooltip:
                                  '${_removed ? 'Restore' : 'Hide'} ${row.$2}',
                              icon: Icon(
                                _removed
                                    ? Icons.restore
                                    : Icons.remove_circle_outline,
                              ),
                              onPressed: () => _archive(row.$1),
                            ),
                          ],
                        ),
                      ),
                  ],
                );
              },
            ),
      ),
      const Padding(
        padding: EdgeInsets.symmetric(horizontal: 20),
        child: Text(
          'Hiding removes an item from entry. Its history stays intact. Use Show hidden to restore it.',
        ),
      ),
      SafeArea(
        top: false,
        child: Padding(
          padding: const EdgeInsets.all(20),
          child: FilledButton.icon(
            onPressed: () => _rename(),
            icon: const Icon(Icons.add),
            label: Text(widget.wallets ? 'Add wallet' : 'Add category'),
          ),
        ),
      ),
    ],
  );
}

class _NameEditor extends StatefulWidget {
  const _NameEditor({
    required this.title,
    required this.initial,
    required this.save,
  });
  final String title;
  final String initial;
  final Future<void> Function(String) save;
  @override
  State<_NameEditor> createState() => _NameEditorState();
}

class _NameEditorState extends State<_NameEditor> {
  late final _name = TextEditingController(text: widget.initial);
  bool _saving = false;
  String? _error;
  @override
  void dispose() {
    _name.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    if (_saving) return;
    setState(() {
      _saving = true;
      _error = null;
    });
    try {
      await widget.save(_name.text);
      if (mounted) Navigator.pop(context);
    } catch (error) {
      if (mounted) {
        setState(
          () => _error = error is ArgumentError
              ? error.message.toString()
              : 'Could not save. Please try again.',
        );
      }
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  @override
  Widget build(BuildContext context) => PopScope(
    canPop: !_saving,
    child: AlertDialog(
      actionsOverflowButtonSpacing: 8,
      buttonPadding: const EdgeInsets.symmetric(horizontal: 4),
      title: Text(widget.title),
      content: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            TextField(
              key: const ValueKey('list-name'),
              controller: _name,
              maxLength: 60,
              enabled: !_saving,
              autofocus: true,
              decoration: const InputDecoration(labelText: 'Name'),
            ),
            if (_error != null)
              Text(
                _error!,
                style: TextStyle(color: Theme.of(context).colorScheme.error),
              ),
          ],
        ),
      ),
      actions: [
        TextButton(
          onPressed: _saving ? null : () => Navigator.pop(context),
          child: const Text('Cancel'),
        ),
        FilledButton(
          onPressed: _saving ? null : _save,
          child: Text(_saving ? 'Saving…' : 'Save'),
        ),
      ],
    ),
  );
}
