import '../../../app/currency_scope.dart';

import 'package:material_ui/material_ui.dart';

import '../../../app/motion.dart';

import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../app/providers.dart';
import '../../../core/money.dart';
import '../data/database.dart';
import '../data/ledger_repository.dart';
import 'saved_actions.dart';

Future<void> showPresetManager(BuildContext context, LedgerSnapshot data) =>
    showModalBottomSheet<void>(
      context: context,
      sheetAnimationStyle: AppMotion.overlay(context, sheet: true),
      isScrollControlled: true,
      useSafeArea: true,
      builder: (_) => FractionallySizedBox(
        heightFactor: 0.85,
        child: _PresetManager(data: data),
      ),
    );

class QuickExpenses extends ConsumerStatefulWidget {
  const QuickExpenses({super.key, required this.data, this.onSaved});
  final Future<void> Function(String id, QuickExpensePreset preset)? onSaved;
  final LedgerSnapshot data;
  @override
  ConsumerState<QuickExpenses> createState() => _QuickExpensesState();
}

class _QuickExpensesState extends ConsumerState<QuickExpenses> {
  bool _busy = false;

  Future<void> _use(QuickExpensePreset preset) async {
    if (_busy) return;
    setState(() => _busy = true);
    final repository = ref.read(ledgerRepositoryProvider);
    final routeContext = Navigator.of(context).context;
    final messenger = ScaffoldMessenger.of(context);
    try {
      final saved = await ref
          .read(presetRepositoryProvider)
          .useWithDetails(preset.id);
      final id = saved.id;
      if (widget.onSaved != null) {
        await widget.onSaved!(id, saved.preset);
        return;
      }
      if (!mounted) return;
      messenger.hideCurrentSnackBar();
      messenger.showSnackBar(
        SnackBar(
          content: Row(
            children: [
              Expanded(
                child: Text(
                  '${saved.preset.name} · ${CurrencyScope.of(context).format(saved.preset.amount)} saved',
                ),
              ),
              TextButton(
                onPressed: () => editSavedEntry(routeContext, repository, id),
                child: const Text('Edit'),
              ),
            ],
          ),
          duration: Duration(seconds: 6),
          action: SnackBarAction(
            label: 'Undo',
            onPressed: () => undoSavedEntry(messenger, repository, id),
          ),
        ),
      );
    } catch (_) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Expense was not saved. Please try again.')),
        );
      }
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final presets = ref.watch(presetsProvider);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        SizedBox(
          width: double.infinity,
          child: Wrap(
            alignment: WrapAlignment.spaceBetween,
            crossAxisAlignment: WrapCrossAlignment.center,
            spacing: 12,
            children: [
              Text(
                'Quick expense',
                style: TextStyle(fontSize: 15, fontWeight: FontWeight.w700),
              ),
              TextButton(
                onPressed: () => showPresetManager(context, widget.data),
                child: Text('Edit shortcuts'),
              ),
            ],
          ),
        ),
        presets.when(
          loading: () => Text('Loading shortcuts…'),
          error: (_, _) => TextButton(
            onPressed: () => ref.invalidate(presetsProvider),
            child: Text('Retry shortcuts'),
          ),
          data: (items) => items.isEmpty
              ? OutlinedButton.icon(
                  onPressed: () => showPresetManager(context, widget.data),
                  icon: Icon(Icons.add),
                  label: Text('Create a shortcut'),
                )
              : SingleChildScrollView(
                  scrollDirection: Axis.horizontal,
                  child: Row(
                    children: [
                      for (final preset in items)
                        Padding(
                          padding: EdgeInsets.only(right: 10),
                          child: Semantics(
                            button: true,
                            enabled: !_busy,
                            onTap: _busy ? null : () => _use(preset),
                            label:
                                'Add ${preset.name}, ${CurrencyScope.of(context).format(preset.amount)}, from ${widget.data.wallets.firstWhere((w) => w.id == preset.walletId).name}',
                            excludeSemantics: true,
                            child: FilledButton.tonal(
                              key: ValueKey('quick-${preset.id}'),
                              onPressed: _busy ? null : () => _use(preset),
                              style: FilledButton.styleFrom(
                                backgroundColor: Theme.of(context)
                                    .colorScheme
                                    .tertiaryContainer,
                                foregroundColor: Theme.of(context)
                                    .colorScheme
                                    .onSurface,
                                padding: EdgeInsets.symmetric(
                                  horizontal: 18,
                                  vertical: 12,
                                ),
                              ),
                              child: Column(
                                mainAxisSize: MainAxisSize.min,
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(
                                    '${preset.name} · ${CurrencyScope.of(context).format(preset.amount)}',
                                    style: TextStyle(
                                      fontWeight: FontWeight.w700,
                                    ),
                                  ),
                                  Text(
                                    widget.data.wallets
                                        .firstWhere(
                                          (w) => w.id == preset.walletId,
                                        )
                                        .name,
                                    style: TextStyle(
                                      fontSize: 11,
                                      fontWeight: FontWeight.w600,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ),
                        ),
                    ],
                  ),
                ),
        ),
      ],
    );
  }
}

class _PresetManager extends ConsumerWidget {
  const _PresetManager({required this.data});
  final LedgerSnapshot data;

  Future<void> _remove(
    BuildContext context,
    WidgetRef ref,
    QuickExpensePreset preset,
  ) async {
    final confirmed = await showDialog<bool>(
      context: context,
      animationStyle: AppMotion.overlay(context),
      builder: (c) => AlertDialog(
        actionsOverflowButtonSpacing: 8,
        buttonPadding: const EdgeInsets.symmetric(horizontal: 4),
        title: Text('Remove ${preset.name}?'),
        content: Text('Existing expenses stay in your history.'),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(c, false),
            child: Text('Cancel'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(c, true),
            child: Text('Remove'),
          ),
        ],
      ),
    );
    if (confirmed != true || !context.mounted) return;
    try {
      await ref.read(presetRepositoryProvider).remove(preset.id);
    } catch (_) {
      if (context.mounted) {
        ScaffoldMessenger.of(
          context,
        ).showSnackBar(SnackBar(content: Text('Could not remove shortcut.')));
      }
    }
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) => Column(
    children: [
      Padding(
        padding: EdgeInsets.fromLTRB(20, 12, 8, 0),
        child: Row(
          children: [
            Expanded(
              child: Text(
                'Expense shortcuts',
                style: TextStyle(fontSize: 22, fontWeight: FontWeight.w700),
              ),
            ),
            IconButton(
              tooltip: 'Close shortcuts',
              onPressed: () => Navigator.pop(context),
              icon: Icon(Icons.close),
            ),
          ],
        ),
      ),
      Padding(
        padding: EdgeInsets.symmetric(horizontal: 20),
        child: Text('Set it up once. Tap it on Home to record an expense.'),
      ),
      Expanded(
        child: ref
            .watch(presetsProvider)
            .when(
              loading: () => Center(child: CircularProgressIndicator()),
              error: (_, _) => Center(
                child: TextButton(
                  onPressed: () => ref.invalidate(presetsProvider),
                  child: Text('Retry'),
                ),
              ),
              data: (items) => ListView(
                padding: EdgeInsets.all(12),
                children: [
                  if (items.isEmpty)
                    Padding(
                      padding: EdgeInsets.all(20),
                      child: Text('No shortcuts yet.'),
                    ),
                  for (final preset in items)
                    ListTile(
                      horizontalTitleGap: 20,
                      minTileHeight: 72,
                      title: Text(
                        '${preset.name} · ${CurrencyScope.of(context).format(preset.amount)}',
                      ),
                      subtitle: Text(
                        '${data.wallets.firstWhere((w) => w.id == preset.walletId).name} · ${data.categories.where((c) => c.id == preset.categoryId).firstOrNull?.name ?? 'No category'}',
                      ),
                      onTap: () => _editPreset(context, data, preset: preset),
                      trailing: IconButton(
                        tooltip: 'Remove ${preset.name}',
                        onPressed: () => _remove(context, ref, preset),
                        icon: Icon(Icons.delete_outline),
                      ),
                    ),
                ],
              ),
            ),
      ),
      SafeArea(
        top: false,
        child: Padding(
          padding: EdgeInsets.all(20),
          child: FilledButton.icon(
            onPressed: () => _editPreset(context, data),
            icon: Icon(Icons.add),
            label: Text('New shortcut'),
          ),
        ),
      ),
    ],
  );
}

Future<void> _editPreset(
  BuildContext context,
  LedgerSnapshot data, {
  QuickExpensePreset? preset,
}) => showDialog<void>(
  context: context,
  animationStyle: AppMotion.overlay(context),
  builder: (_) => _PresetEditor(data: data, preset: preset),
);

class _PresetEditor extends ConsumerStatefulWidget {
  const _PresetEditor({required this.data, this.preset});
  final LedgerSnapshot data;
  final QuickExpensePreset? preset;
  @override
  ConsumerState<_PresetEditor> createState() => _PresetEditorState();
}

class _PresetEditorState extends ConsumerState<_PresetEditor> {
  late final _name = TextEditingController(text: widget.preset?.name ?? '');
  late final _amount = TextEditingController(
    text: widget.preset == null
        ? ''
        : '${widget.preset!.amount ~/ 100}.${(widget.preset!.amount % 100).toString().padLeft(2, '0')}',
  );
  late String _wallet =
      widget.preset?.walletId ??
      widget.data.activeWallets.firstOrNull?.id ??
      '';
  late String _category = widget.preset?.categoryId ?? '';
  bool _saving = false;
  String? _error;
  @override
  void dispose() {
    _name.dispose();
    _amount.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    if (_saving) return;
    setState(() {
      _saving = true;
      _error = null;
    });
    try {
      await ref
          .read(presetRepositoryProvider)
          .save(
            id: widget.preset?.id,
            name: _name.text,
            amount: Money.parse(_amount.text),
            walletId: _wallet,
            categoryId: _category.isEmpty ? null : _category,
          );
      if (mounted) Navigator.pop(context);
    } catch (_) {
      if (mounted) {
        setState(
          () => _error = 'Use a name (1–60 characters), a positive amount, and a valid wallet/category.',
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
      title: Text(widget.preset == null ? 'New shortcut' : 'Edit shortcut'),
      content: SizedBox(
        width: 400,
        child: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              TextField(
                key: ValueKey('preset-name'),
                controller: _name,
                maxLength: 60,
                enabled: !_saving,
                decoration: InputDecoration(
                  labelText: 'Name',
                  hintText: 'Parking',
                ),
              ),
              SizedBox(height: 12),
              TextField(
                key: ValueKey('preset-amount'),
                controller: _amount,
                enabled: !_saving,
                keyboardType: TextInputType.numberWithOptions(decimal: true),
                decoration: InputDecoration(
                  labelText: 'Amount',
                  prefixText: '${CurrencyScope.of(context).symbol} ',
                ),
              ),
              SizedBox(height: 16),
              DropdownButtonFormField<String>(
                initialValue: _wallet,
                isExpanded: true,
                decoration: InputDecoration(labelText: 'Pay from'),
                items: widget.data.activeWallets
                    .map(
                      (w) => DropdownMenuItem(value: w.id, child: Text(w.name)),
                    )
                    .toList(),
                onChanged: _saving ? null : (v) => setState(() => _wallet = v!),
              ),
              SizedBox(height: 16),
              DropdownButtonFormField<String>(
                initialValue: _category,
                isExpanded: true,
                decoration: InputDecoration(labelText: 'Category'),
                items: [
                  DropdownMenuItem(value: '', child: Text('No category')),
                  ...widget.data.activeCategories
                      .where((c) => c.kind == 'expense')
                      .map(
                        (c) =>
                            DropdownMenuItem(value: c.id, child: Text(c.name)),
                      ),
                ],
                onChanged: _saving
                    ? null
                    : (v) => setState(() => _category = v!),
              ),
              if (_error != null)
                Padding(
                  padding: EdgeInsets.only(top: 12),
                  child: Text(
                    _error!,
                    style: TextStyle(
                      color: Theme.of(context).colorScheme.error,
                    ),
                  ),
                ),
            ],
          ),
        ),
      ),
      actions: [
        TextButton(
          onPressed: _saving ? null : () => Navigator.pop(context),
          child: Text('Cancel'),
        ),
        FilledButton(
          onPressed: _saving ? null : _save,
          child: Text(_saving ? 'Saving…' : 'Save shortcut'),
        ),
      ],
    ),
  );
}
