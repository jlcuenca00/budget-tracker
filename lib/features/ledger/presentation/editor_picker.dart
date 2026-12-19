import 'package:material_ui/material_ui.dart';

import '../../../app/motion.dart';

class EditorPickerOption {
  const EditorPickerOption(this.value, this.label, this.icon);
  final String value, label;
  final IconData icon;
}

/// One compact value row; choices apply immediately, dismissal changes nothing.
class EditorPicker extends StatefulWidget {
  const EditorPicker({
    super.key,
    required this.label,
    required this.value,
    required this.options,
    required this.onChanged,
    this.enabled = true,
    this.prefix = '',
  });
  final String label, value, prefix;
  final List<EditorPickerOption> options;
  final ValueChanged<String> onChanged;
  final bool enabled;
  @override
  State<EditorPicker> createState() => _EditorPickerState();
}

class _EditorPickerState extends State<EditorPicker> {
  bool _open = false;
  Future<void> _choose() async {
    if (!widget.enabled || _open) return;
    setState(() => _open = true);
    FocusScope.of(context).unfocus();
    try {
      final value = await showModalBottomSheet<String>(
        context: context,
        isScrollControlled: true,
        useSafeArea: true,
        showDragHandle: true,
        isDismissible: true,
        enableDrag: true,
        barrierColor: Colors.black.withValues(alpha: 0.42),
        sheetAnimationStyle: AppMotion.overlay(context, sheet: true),
        shape: const RoundedRectangleBorder(
          borderRadius: BorderRadius.vertical(top: Radius.circular(28)),
        ),
        clipBehavior: Clip.antiAlias,
        constraints: const BoxConstraints(maxWidth: 640),
        builder: (_) => _PickerChoices(
          label: widget.label,
          value: widget.value,
          options: widget.options,
        ),
      );
      if (mounted && value != null && value != widget.value) {
        widget.onChanged(value);
      }
    } finally {
      if (mounted) setState(() => _open = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    final option = widget.options
        .where((o) => o.value == widget.value)
        .firstOrNull;
    final title = option?.label ?? 'Choose ${widget.label.toLowerCase()}';
    return Semantics(
      label: widget.label,
      button: true,
      enabled: widget.enabled,
      child: Tooltip(
        message: '${widget.label}: $title',
        child: Material(
          color: colors.surfaceContainerLow,
          borderRadius: BorderRadius.circular(18),
          clipBehavior: Clip.antiAlias,
          child: InkWell(
            onTap: widget.enabled ? _choose : null,
            child: ConstrainedBox(
              constraints: const BoxConstraints(minHeight: 56),
              child: Padding(
                padding: const EdgeInsets.symmetric(
                  horizontal: 16,
                  vertical: 12,
                ),
                child: Row(
                  children: [
                    Icon(
                      option?.icon ?? Icons.account_balance_wallet_outlined,
                      size: 22,
                      color: colors.onSurfaceVariant,
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Text(
                        '${widget.prefix}$title',
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                          fontSize: 16,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ),
                    const SizedBox(width: 12),
                    const Icon(Icons.expand_more, size: 22),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _PickerChoices extends StatefulWidget {
  const _PickerChoices({
    required this.label,
    required this.value,
    required this.options,
  });
  final String label, value;
  final List<EditorPickerOption> options;
  @override
  State<_PickerChoices> createState() => _PickerChoicesState();
}

class _PickerChoicesState extends State<_PickerChoices> {
  final _search = TextEditingController();
  String _query = '';
  @override
  void dispose() {
    _search.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    final choices = widget.options
        .where(
          (o) =>
              o.value.isEmpty ||
              o.label.toLowerCase().contains(_query.trim().toLowerCase()),
        )
        .toList();
    return AnimatedPadding(
      padding: EdgeInsets.only(bottom: MediaQuery.viewInsetsOf(context).bottom),
      duration: AppMotion.duration(context, AppMotion.touch),
      child: ConstrainedBox(
        constraints: BoxConstraints(
          maxHeight: MediaQuery.sizeOf(context).height * 0.72,
        ),
        child: SafeArea(
          top: false,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Padding(
                padding: const EdgeInsets.fromLTRB(24, 0, 24, 16),
                child: Text(
                  widget.label,
                  style: const TextStyle(
                    fontSize: 22,
                    fontWeight: FontWeight.w800,
                  ),
                ),
              ),
              if (widget.options.length > 8)
                Padding(
                  padding: const EdgeInsets.fromLTRB(20, 0, 20, 12),
                  child: TextField(
                    key: const ValueKey('editor-picker-search'),
                    controller: _search,
                    decoration: InputDecoration(
                      hintText: 'Search',
                      prefixIcon: const Icon(Icons.search),
                      suffixIcon: _query.isEmpty
                          ? null
                          : IconButton(
                              tooltip: 'Clear search',
                              icon: const Icon(Icons.close),
                              onPressed: () {
                                _search.clear();
                                setState(() => _query = '');
                              },
                            ),
                    ),
                    onChanged: (value) => setState(() => _query = value),
                  ),
                ),
              if (choices.isEmpty)
                Padding(
                  padding: const EdgeInsets.all(24),
                  child: Text(
                    widget.options.isEmpty
                        ? 'No choices yet. Add one in Settings.'
                        : 'No matches',
                  ),
                ),
              Flexible(
                child: ListView.builder(
                  key: const ValueKey('editor-picker-options'),
                  shrinkWrap: true,
                  padding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
                  itemCount: choices.length,
                  itemBuilder: (context, index) {
                    final choice = choices[index];
                    final selected = choice.value == widget.value;
                    return Padding(
                      padding: const EdgeInsets.only(bottom: 6),
                      child: Semantics(
                        selected: selected,
                        child: Ink(
                          decoration: BoxDecoration(
                            color: selected
                                ? colors.secondaryContainer
                                : Colors.transparent,
                            borderRadius: BorderRadius.circular(16),
                          ),
                          child: InkWell(
                            key: ValueKey('editor-option-${choice.value}'),
                            borderRadius: BorderRadius.circular(16),
                            onTap: () => Navigator.pop(context, choice.value),
                            child: ConstrainedBox(
                              constraints: const BoxConstraints(minHeight: 56),
                              child: Padding(
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 14,
                                  vertical: 12,
                                ),
                                child: Row(
                                  children: [
                                    Icon(
                                      choice.icon,
                                      size: 22,
                                      color: selected
                                          ? colors.onSecondaryContainer
                                          : colors.onSurfaceVariant,
                                    ),
                                    const SizedBox(width: 14),
                                    Expanded(
                                      child: Text(
                                        choice.label,
                                        style: TextStyle(
                                          fontSize: 16,
                                          fontWeight: selected
                                              ? FontWeight.w700
                                              : FontWeight.w500,
                                        ),
                                      ),
                                    ),
                                    const SizedBox(width: 12),
                                    SizedBox(
                                      width: 22,
                                      child: selected
                                          ? Icon(
                                              Icons.check,
                                              size: 22,
                                              color:
                                                  colors.onSecondaryContainer,
                                            )
                                          : null,
                                    ),
                                  ],
                                ),
                              ),
                            ),
                          ),
                        ),
                      ),
                    );
                  },
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
