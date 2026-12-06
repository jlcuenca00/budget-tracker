import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'app/theme.dart';
import 'app/providers.dart';
import 'features/ledger/data/preferences_repository.dart';
import 'features/ledger/presentation/home.dart';

void main() {
  WidgetsFlutterBinding.ensureInitialized();
  runApp(const ProviderScope(child: MoneyTrackerApp()));
}

class MoneyTrackerApp extends ConsumerWidget {
  const MoneyTrackerApp({super.key});
  @override
  Widget build(BuildContext context, WidgetRef ref) => MaterialApp(
    title: 'Money Tracker',
    debugShowCheckedModeBanner: false,
    showPerformanceOverlay: const bool.fromEnvironment('PERF_OVERLAY'),
    theme: buildTheme(),
    darkTheme: buildTheme(dark: true),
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
