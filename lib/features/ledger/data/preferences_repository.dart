import 'database.dart';

enum PreferredTheme { system, light, dark }

class AppPreferences {
  const AppPreferences({
    this.theme = PreferredTheme.system,
    this.sound = true,
    this.haptics = true,
    this.walletId,
    this.navigationHintDismissed = false,
  });
  final PreferredTheme theme;
  final bool sound;
  final bool haptics;
  final String? walletId;
  final bool navigationHintDismissed;
}

class PreferencesRepository {
  PreferencesRepository(this.db);
  final AppDatabase db;
  Stream<AppPreferences> watch() => db.select(db.appSettings).watch().map((
    rows,
  ) {
    final values = {for (final row in rows) row.key: row.value};
    return AppPreferences(
      theme:
          PreferredTheme.values
              .where((t) => t.name == values['theme'])
              .firstOrNull ??
          PreferredTheme.system,
      sound: values['sound'] != 'false',
      haptics: values['haptics'] != 'false',
      walletId: values['wallet'],
      navigationHintDismissed: values['navigation_hint_dismissed'] == 'true',
    );
  });
  Future<void> _set(String key, String value) => db
      .into(db.appSettings)
      .insertOnConflictUpdate(
        AppSettingsCompanion.insert(key: key, value: value),
      );
  Future<void> setTheme(PreferredTheme value) => _set('theme', value.name);
  Future<void> setSound(bool value) => _set('sound', '$value');
  Future<void> setHaptics(bool value) => _set('haptics', '$value');
  Future<void> dismissNavigationHint() =>
      _set('navigation_hint_dismissed', 'true');
  Future<void> setWallet(String id) => _set('wallet', id);
}
