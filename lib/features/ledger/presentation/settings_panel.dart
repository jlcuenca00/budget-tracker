import '../domain/budget.dart';

import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../app/providers.dart';
import '../data/preferences_repository.dart';
import 'list_manager.dart';
import 'quick_expenses.dart' show expenseShortcutIcon;
import '../../onboarding/onboarding.dart';

class SettingsPanel extends ConsumerWidget {
  const SettingsPanel({super.key, this.onPresets, this.onHistory});
  final VoidCallback? onPresets, onHistory;
  Future<void> _save(BuildContext context, Future<void> action) async {
    try {
      await action;
    } catch (_) {
      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('Could not save setting. Please try again.'),
            persist: false,
          ),
        );
      }
    }
  }

  Widget _section(BuildContext context, String label, List<Widget> children) =>
      Padding(
        padding: const EdgeInsets.only(bottom: 24),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(4, 0, 4, 10),
              child: Text(
                label,
                style: Theme.of(context).textTheme.titleSmall?.copyWith(
                  color: Theme.of(context).colorScheme.onSurfaceVariant,
                ),
              ),
            ),
            Material(
              color: Theme.of(context).colorScheme.surfaceContainerLow,
              borderRadius: BorderRadius.circular(24),
              clipBehavior: Clip.antiAlias,
              child: Padding(
                padding: const EdgeInsets.symmetric(vertical: 6),
                child: Column(children: children),
              ),
            ),
          ],
        ),
      );

  Widget _row(
    IconData icon,
    String title, {
    String? subtitle,
    VoidCallback? onTap,
    Widget? trailing,
  }) => ListTile(
    minTileHeight: 64,
    contentPadding: const EdgeInsets.symmetric(horizontal: 18, vertical: 4),
    leading: Icon(icon, size: 24),
    title: Text(title, style: const TextStyle(fontWeight: FontWeight.w600)),
    subtitle: subtitle == null ? null : Text(subtitle),
    trailing:
        trailing ??
        (onTap == null ? null : const Icon(Icons.chevron_right_rounded)),
    onTap: onTap,
  );

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final state = ref.watch(preferencesProvider);
    final prefs = state.asData?.value ?? const AppPreferences();
    final store = ref.read(preferencesRepositoryProvider);
    final enabled = state.hasValue && !state.hasError;
    final budget = ref.watch(budgetProvider);
    final rollover = budget.asData?.value.rollover ?? BudgetRollover.spread;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        _section(context, 'Appearance', [
          _row(Icons.palette_outlined, 'Theme'),
          Padding(
            padding: const EdgeInsets.fromLTRB(18, 0, 18, 12),
            child: Align(
              alignment: Alignment.centerLeft,
              child: Wrap(
                key: const ValueKey('theme-picker'),
                spacing: 8,
                runSpacing: 4,
                children: [
                  for (final item in PreferredTheme.values)
                    ChoiceChip(
                      key: ValueKey('theme-${item.name}'),
                      showCheckmark: false,
                      avatar: Icon(switch (item) {
                        PreferredTheme.system => Icons.brightness_auto_outlined,
                        PreferredTheme.light => Icons.light_mode_outlined,
                        PreferredTheme.dark => Icons.dark_mode_outlined,
                      }, size: 18),
                      label: Text(
                        '${item.name[0].toUpperCase()}${item.name.substring(1)}',
                      ),
                      selected: prefs.theme == item,
                      materialTapTargetSize: MaterialTapTargetSize.padded,
                      onSelected: enabled
                          ? (_) {
                              if (item != prefs.theme) {
                                _save(context, store.setTheme(item));
                              }
                            }
                          : null,
                    ),
                ],
              ),
            ),
          ),
        ]),
        _section(context, 'Budget', [
          _row(
            Icons.savings_outlined,
            'Unused daily allowance',
            subtitle: 'Applies to the current and future budgets',
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(18, 0, 18, 16),
            child: Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                for (final mode in BudgetRollover.values)
                  ChoiceChip(
                    key: ValueKey('budget-rollover-${mode.name}'),
                    showCheckmark: false,
                    label: Text(
                      mode == BudgetRollover.spread
                          ? 'Distribute'
                          : 'Carry forward',
                    ),
                    selected: rollover == mode,
                    onSelected: budget.hasValue && !budget.hasError
                        ? (_) {
                            if (rollover != mode) {
                              _save(
                                context,
                                ref
                                    .read(budgetRepositoryProvider)
                                    .setRollover(mode),
                              );
                            }
                          }
                        : null,
                  ),
              ],
            ),
          ),
          if (budget.hasError)
            TextButton(
              onPressed: () => ref.invalidate(budgetProvider),
              child: const Text('Retry budget settings'),
            ),
        ]),
        _section(context, 'Feedback', [
          SwitchListTile(
            secondary: const Icon(Icons.volume_up_outlined),
            title: const Text('Sound effects'),
            contentPadding: const EdgeInsets.symmetric(
              horizontal: 18,
              vertical: 4,
            ),
            value: prefs.sound,
            onChanged: enabled
                ? (value) => _save(context, store.setSound(value))
                : null,
          ),
          SwitchListTile(
            secondary: const Icon(Icons.vibration_rounded),
            title: const Text('Vibration'),
            contentPadding: const EdgeInsets.symmetric(
              horizontal: 18,
              vertical: 4,
            ),
            value: prefs.haptics,
            onChanged: enabled
                ? (value) => _save(context, store.setHaptics(value))
                : null,
          ),
        ]),
        _section(context, 'Your lists', [
          _row(
            Icons.account_balance_wallet_outlined,
            'Wallets',
            onTap: () => showListManager(context, wallets: true),
          ),
          _row(
            Icons.sell_outlined,
            'Categories',
            onTap: () => showListManager(context, wallets: false),
          ),
          if (onPresets != null)
            _row(expenseShortcutIcon, 'Expense shortcuts', onTap: onPresets),
          if (onHistory != null)
            _row(Icons.search_rounded, 'Search transactions', onTap: onHistory),
        ]),
        _section(context, 'Help', [
          _row(
            Icons.touch_app_outlined,
            'Replay walkthrough',
            onTap: () => showOnboarding(context),
          ),
        ]),
        if (state.hasError)
          TextButton.icon(
            onPressed: () => ref.invalidate(preferencesProvider),
            icon: const Icon(Icons.refresh),
            label: const Text('Retry settings'),
          ),
        Text(
          'On this device · no account required',
          textAlign: TextAlign.center,
          style: Theme.of(context).textTheme.bodySmall
              ?.copyWith(color: Theme.of(context).colorScheme.onSurfaceVariant),
        ),
        const SizedBox(height: 16),
      ],
    );
  }
}
