import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../app/motion.dart';
import '../../../app/providers.dart';
import '../../../core/currencies.dart';

Future<void> showCurrencyPicker(BuildContext context) =>
    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      showDragHandle: true,
      sheetAnimationStyle: AppMotion.overlay(context, sheet: true),
      backgroundColor: Theme.of(context).brightness == Brightness.dark
          ? const Color(0xFF39312C)
          : const Color(0xFFF9F2E9),
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(32)),
      ),
      builder: (context) => Padding(
        padding: EdgeInsets.only(
          bottom: MediaQuery.viewInsetsOf(context).bottom,
        ),
        child: SizedBox(
          height: MediaQuery.sizeOf(context).height * .74,
          child: const _CurrencyPicker(),
        ),
      ),
    );

class _CurrencyPicker extends ConsumerStatefulWidget {
  const _CurrencyPicker();
  @override
  ConsumerState<_CurrencyPicker> createState() => _CurrencyPickerState();
}

class _CurrencyPickerState extends ConsumerState<_CurrencyPicker> {
  final _search = TextEditingController();
  String _query = '';
  String? _error;
  bool _saving = false;
  @override
  void dispose() {
    _search.dispose();
    super.dispose();
  }

  Future<void> _choose(String code, String selected) async {
    if (_saving) return;
    if (code == selected) {
      Navigator.pop(context);
      return;
    }
    setState(() {
      _saving = true;
      _error = null;
    });
    try {
      await ref.read(preferencesRepositoryProvider).setCurrency(code);
      if (mounted) Navigator.pop(context);
    } catch (_) {
      if (mounted)
        setState(() {
          _saving = false;
          _error = 'Could not change currency. Try again.';
        });
    }
  }

  @override
  Widget build(BuildContext context) {
    final selected =
        ref.watch(preferencesProvider).asData?.value.currency ?? 'PHP';
    final colors = Theme.of(context).colorScheme;
    final query = _query.trim().toLowerCase();
    final matches = Currencies.all
        .where(
          (c) =>
              '${c.code} ${c.name} ${c.symbol}'.toLowerCase().contains(query),
        )
        .toList();
    return Column(
      key: const ValueKey('currency-picker'),
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(24, 0, 12, 8),
          child: Row(
            children: [
              Expanded(
                child: Text(
                  'Currency',
                  style: Theme.of(context).textTheme.headlineSmall
                      ?.copyWith(fontWeight: FontWeight.w800),
                ),
              ),
              IconButton.filledTonal(
                tooltip: 'Close currency picker',
                onPressed: _saving ? null : () => Navigator.pop(context),
                icon: const Icon(Icons.close),
              ),
            ],
          ),
        ),
        const Padding(
          padding: EdgeInsets.symmetric(horizontal: 24),
          child: Align(
            alignment: Alignment.centerLeft,
            child: Text(
              'Changes labels, never amounts.\nUp to 2 decimals · no exchange conversion.',
            ),
          ),
        ),
        Padding(
          padding: const EdgeInsets.fromLTRB(20, 16, 20, 12),
          child: TextField(
            key: const ValueKey('currency-search'),
            controller: _search,
            enabled: !_saving,
            onChanged: (value) => setState(() => _query = value),
            decoration: const InputDecoration(
              hintText: 'Search currency or code',
              prefixIcon: Icon(Icons.search),
            ),
          ),
        ),
        if (_error != null)
          Padding(
            padding: const EdgeInsets.all(12),
            child: Text(_error!, style: TextStyle(color: colors.error)),
          ),
        if (_saving) const LinearProgressIndicator(),
        Expanded(
          child: matches.isEmpty
              ? const Center(child: Text('No matching currencies'))
              : ListView.separated(
                  key: const ValueKey('currency-options'),
                  padding: const EdgeInsets.fromLTRB(20, 0, 20, 24),
                  itemCount: matches.length,
                  separatorBuilder: (_, _) => const SizedBox(height: 4),
                  itemBuilder: (context, index) {
                    final item = matches[index];
                    final active = item.code == selected;
                    return Ink(
                      decoration: BoxDecoration(
                        color: active
                            ? colors.secondaryContainer
                            : Colors.transparent,
                        borderRadius: BorderRadius.circular(18),
                      ),
                      child: ListTile(
                        key: ValueKey('currency-${item.code}'),
                        minTileHeight: 64,
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(18),
                        ),
                        selected: active,
                        enabled: !_saving,
                        leading: SizedBox(
                          width: 48,
                          child: FittedBox(
                            fit: BoxFit.scaleDown,
                            child: Text(
                              item.symbol,
                              style: const TextStyle(
                                fontSize: 24,
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                          ),
                        ),
                        title: Text(
                          item.code,
                          style: const TextStyle(fontWeight: FontWeight.w700),
                        ),
                        subtitle: Text(item.name),
                        trailing: active
                            ? const Icon(Icons.check_rounded)
                            : null,
                        onTap: () => _choose(item.code, selected),
                      ),
                    );
                  },
                ),
        ),
      ],
    );
  }
}
