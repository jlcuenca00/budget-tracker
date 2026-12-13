import 'package:material_ui/material_ui.dart';
import 'package:flutter/services.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'app/theme.dart';
import 'app/currency_scope.dart';
import 'core/currencies.dart';
import 'app/motion.dart';
import 'app/providers.dart';
import 'features/ledger/data/preferences_repository.dart';
import 'features/ledger/presentation/home.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  LicenseRegistry.addLicense(() async* {
    yield LicenseEntryWithLineBreaks([
      'Unicode CLDR',
    ], await rootBundle.loadString('assets/licenses/UNICODE.txt'));
  });
  await SystemChrome.setEnabledSystemUIMode(SystemUiMode.edgeToEdge);
  runApp(const ProviderScope(child: MoneyTrackerApp()));
}

class MoneyTrackerApp extends ConsumerStatefulWidget {
  const MoneyTrackerApp({super.key});
  @override
  ConsumerState<MoneyTrackerApp> createState() => _MoneyTrackerAppState();
}

class _MoneyTrackerAppState extends ConsumerState<MoneyTrackerApp>
    with WidgetsBindingObserver {
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
  }

  @override
  void didChangeAccessibilityFeatures() {
    if (mounted) setState(() {});
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final currency = Currencies.find(
      ref.watch(
        preferencesProvider.select(
          (state) => state.asData?.value.currency ?? 'PHP',
        ),
      ),
    );
    return MaterialApp(
      title: 'Money Tracker',
      builder: (context, child) => CurrencyScope(
        currency: currency,
        child: child ?? const SizedBox.shrink(),
      ),
      debugShowCheckedModeBanner: false,
      showPerformanceOverlay: const bool.fromEnvironment('PERF_OVERLAY'),
      theme: buildTheme(),
      darkTheme: buildTheme(dark: true),
      themeAnimationStyle: AppMotion.reduced(context)
          ? AnimationStyle.noAnimation
          : const AnimationStyle(
              duration: AppMotion.change,
              curve: AppMotion.settle,
            ),
      themeMode: switch (ref.watch(
        preferencesProvider.select(
          (state) => state.asData?.value.theme ?? PreferredTheme.system,
        ),
      )) {
        PreferredTheme.system => ThemeMode.system,
        PreferredTheme.light => ThemeMode.light,
        PreferredTheme.dark => ThemeMode.dark,
      },
      home: HomeScreen(),
    );
  }
}
