import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../app/providers.dart';
import '../data/preferences_repository.dart';
import 'list_manager.dart';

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
          ),
        );
      }
    }
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final state = ref.watch(preferencesProvider);
    final prefs = state.asData?.value ?? const AppPreferences();
    final store = ref.read(preferencesRepositoryProvider);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const Text(
          'Appearance',
          style: TextStyle(fontSize: 19, fontWeight: FontWeight.w700),
        ),
        ListTile(
          contentPadding: EdgeInsets.zero,
          title: const Text('Theme'),
          trailing: DropdownButton<PreferredTheme>(
            key: const ValueKey('theme-picker'),
            value: prefs.theme,
            items: const [
              DropdownMenuItem(
                value: PreferredTheme.system,
                child: Text('System'),
              ),
              DropdownMenuItem(
                value: PreferredTheme.light,
                child: Text('Light'),
              ),
              DropdownMenuItem(value: PreferredTheme.dark, child: Text('Dark')),
            ],
            onChanged: state.hasError
                ? null
                : (v) {
                    if (v != null) _save(context, store.setTheme(v));
                  },
          ),
        ),
        const SizedBox(height: 20),
        const Text(
          'Feedback',
          style: TextStyle(fontSize: 19, fontWeight: FontWeight.w700),
        ),
        SwitchListTile(
          contentPadding: EdgeInsets.zero,
          title: const Text('Sound effects'),
          value: prefs.sound,
          onChanged: (v) => _save(context, store.setSound(v)),
        ),
        SwitchListTile(
          contentPadding: EdgeInsets.zero,
          title: const Text('Vibration'),
          value: prefs.haptics,
          onChanged: (v) => _save(context, store.setHaptics(v)),
        ),
        const Text(
          'Animations follow your Android accessibility settings. Use the system Remove animations option to reduce motion.',
        ),
        const SizedBox(height: 20),
        const Text(
          'Your lists',
          style: TextStyle(fontSize: 19, fontWeight: FontWeight.w700),
        ),
        ListTile(
          contentPadding: EdgeInsets.zero,
          title: const Text('Wallets'),
          subtitle: const Text('Add, rename, hide or restore accounts'),
          trailing: const Icon(Icons.chevron_right),
          onTap: () => showListManager(context, wallets: true),
        ),
        ListTile(
          contentPadding: EdgeInsets.zero,
          title: const Text('Categories'),
          subtitle: const Text('Customize expense and income categories'),
          trailing: const Icon(Icons.chevron_right),
          onTap: () => showListManager(context, wallets: false),
        ),
        if (onPresets != null)
          ListTile(
            contentPadding: EdgeInsets.zero,
            title: const Text('Expense shortcuts'),
            subtitle: const Text('Set up one-tap expenses'),
            trailing: const Icon(Icons.chevron_right),
            onTap: onPresets,
          ),
        if (onHistory != null)
          ListTile(
            contentPadding: EdgeInsets.zero,
            title: const Text('Search transactions'),
            trailing: const Icon(Icons.search),
            onTap: onHistory,
          ),
        if (state.hasError)
          TextButton(
            onPressed: () => ref.invalidate(preferencesProvider),
            child: const Text('Retry settings'),
          ),
        const Divider(height: 40),
        const Text('Saved on this device. No account required.'),
        const SizedBox(height: 12),
        const Text('Backups, CSV export and paired Wi-Fi sync are planned.'),
      ],
    );
  }
}
