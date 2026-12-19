import 'database.dart';
import '../../../core/currencies.dart';

enum PreferredTheme { system, light, dark }

class AppPreferences {
  const AppPreferences({
    this.theme = PreferredTheme.system,
    this.currency = 'PHP',
    this.sound = true,
    this.haptics = true,
    this.walletId,
    this.navigationHintDismissed = false,
    this.onboardingCompleted = false,
  });
  final PreferredTheme theme;
  final String currency;
  final bool sound;
  final bool haptics;
  final String? walletId;
  final bool navigationHintDismissed;
  final bool onboardingCompleted;

  @override
  bool operator ==(Object other) =>
      other is AppPreferences &&
      theme == other.theme &&
      currency == other.currency &&
      sound == other.sound &&
      haptics == other.haptics &&
      walletId == other.walletId &&
      navigationHintDismissed == other.navigationHintDismissed &&
      onboardingCompleted == other.onboardingCompleted;
  @override
  int get hashCode => Object.hash(
    theme,
    currency,
    sound,
    haptics,
    walletId,
    navigationHintDismissed,
    onboardingCompleted,
  );
}

class PreferencesRepository {
  PreferencesRepository(this.db);
  final AppDatabase db;
  Stream<AppPreferences> watch() =>
      (db.select(db.appSettings)..where(
            (row) => row.key.isIn(const [
              'theme',
              'currency',
              'sound',
              'haptics',
              'wallet',
              'navigation_hint_dismissed',
              'onboarding_version',
            ]),
          ))
          .watch()
          .map((rows) {
            final values = {for (final row in rows) row.key: row.value};
            return AppPreferences(
              theme:
                  PreferredTheme.values
                      .where((t) => t.name == values['theme'])
                      .firstOrNull ??
                  PreferredTheme.system,
              currency: Currencies.find(values['currency']).code,
              sound: values['sound'] != 'false',
              haptics: values['haptics'] != 'false',
              walletId: values['wallet'],
              navigationHintDismissed:
                  values['navigation_hint_dismissed'] == 'true',
              onboardingCompleted: values['onboarding_version'] == '3',
            );
          })
          .distinct();
  Future<void> _set(String key, String value) => db
      .into(db.appSettings)
      .insertOnConflictUpdate(
        AppSettingsCompanion.insert(key: key, value: value),
      );
  Future<void> setCurrency(String code) {
    if (!Currencies.all.any((c) => c.code == code)) {
      throw ArgumentError('Unknown currency');
    }
    return _set('currency', code);
  }

  Future<void> setTheme(PreferredTheme value) => _set('theme', value.name);
  Future<void> setSound(bool value) => _set('sound', '$value');
  Future<void> setHaptics(bool value) => _set('haptics', '$value');
  Future<void> dismissNavigationHint() =>
      _set('navigation_hint_dismissed', 'true');
  Future<void> completeOnboarding() => _set('onboarding_version', '3');
  Future<void> setWallet(String id) => _set('wallet', id);
}
