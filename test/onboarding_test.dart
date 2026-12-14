import 'dart:async';

import 'package:drift/native.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:money_tracker/app/providers.dart';
import 'package:money_tracker/app/theme.dart';
import 'package:money_tracker/features/ledger/data/database.dart';
import 'package:money_tracker/features/ledger/data/preferences_repository.dart';
import 'package:money_tracker/features/onboarding/onboarding.dart';

void main() {
  test('completion is persisted without writing financial records', () async {
    final db = AppDatabase.forTesting(NativeDatabase.memory());
    addTearDown(db.close);
    final preferences = PreferencesRepository(db);
    expect((await preferences.watch().first).onboardingCompleted, isFalse);
    final before = await db.select(db.entries).get();
    await preferences.completeOnboarding();
    expect((await preferences.watch().first).onboardingCompleted, isTrue);
    expect((await db.select(db.entries).get()).length, before.length);
  });

  testWidgets('practice save stays in the demo; skip has one completion', (
    tester,
  ) async {
    var finishes = 0;
    final pending = Completer<void>();
    await tester.pumpWidget(
      MaterialApp(
        theme: buildTheme(),
        home: OnboardingScreen(
          onFinish: () {
            finishes++;
            return pending.future;
          },
        ),
      ),
    );
    await tester.ensureVisible(find.byKey(const ValueKey('demo-key-5')));
    await tester.tap(find.byKey(const ValueKey('demo-key-5')));
    await tester.pumpAndSettle();
    await tester.ensureVisible(find.byTooltip('Save demo amount'));
    await tester.tap(find.byTooltip('Save demo amount'));
    await tester.pumpAndSettle();
    expect(find.textContaining('Nothing saved here.'), findsOneWidget);
    expect(finishes, 0);
    await tester.tap(find.byKey(const ValueKey('onboarding-skip')));
    await tester.tap(
      find.byKey(const ValueKey('onboarding-skip')),
      warnIfMissed: false,
    );
    expect(finishes, 1);
    pending.complete();
    await tester.pumpAndSettle();
  });

  testWidgets('failure keeps the walkthrough open and allows retry', (
    tester,
  ) async {
    var attempts = 0;
    await tester.pumpWidget(
      MaterialApp(
        home: OnboardingScreen(
          onFinish: () async {
            attempts++;
            throw StateError('preference write failed');
          },
        ),
      ),
    );
    await tester.tap(find.byKey(const ValueKey('onboarding-skip')));
    await tester.pumpAndSettle();
    expect(find.textContaining('Could not remember'), findsOneWidget);
    await tester.tap(find.byKey(const ValueKey('onboarding-skip')));
    await tester.pumpAndSettle();
    expect(attempts, 2);
  });

  for (final dark in [false, true]) {
    testWidgets('steps fit a short narrow screen with large text; dark=$dark', (
      tester,
    ) async {
      tester.view.physicalSize = const Size(320, 640);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);
      var finishes = 0;
      await tester.pumpWidget(
        MaterialApp(
          theme: buildTheme(dark: dark),
          builder: (_, child) => MediaQuery(
            data: const MediaQueryData(
              disableAnimations: true,
              textScaler: TextScaler.linear(1.4),
            ),
            child: child!,
          ),
          home: OnboardingScreen(
            onFinish: () async {
              finishes++;
            },
          ),
        ),
      );
      for (var step = 0; step < 4; step++) {
        expect(find.byKey(ValueKey('onboarding-step-$step')), findsOneWidget);
        expect(tester.takeException(), isNull);
        await tester.tap(find.byKey(const ValueKey('onboarding-next')));
        await tester.pumpAndSettle();
      }
      expect(finishes, 1);
    });
  }

  testWidgets(
    'gate waits for preferences and mounts Home only after completion',
    (tester) async {
      final prefs = StreamController<AppPreferences>();
      addTearDown(prefs.close);
      await tester.pumpWidget(
        ProviderScope(
          overrides: [preferencesProvider.overrideWith((ref) => prefs.stream)],
          child: const MaterialApp(
            home: OnboardingGate(child: Text('real-home')),
          ),
        ),
      );
      expect(find.text('real-home'), findsNothing);
      prefs.add(const AppPreferences());
      await tester.pumpAndSettle();
      expect(find.byType(OnboardingScreen), findsOneWidget);
      expect(find.text('real-home'), findsNothing);
      prefs.add(const AppPreferences(onboardingCompleted: true));
      await tester.pumpAndSettle();
      expect(find.byType(OnboardingScreen), findsNothing);
      expect(find.text('real-home'), findsOneWidget);
    },
  );

  testWidgets('replay closes without replacing the underlying screen', (
    tester,
  ) async {
    await tester.pumpWidget(
      MaterialApp(
        home: Builder(
          builder: (context) => Scaffold(
            body: TextButton(
              onPressed: () => showOnboarding(context),
              child: const Text('Replay'),
            ),
          ),
        ),
      ),
    );
    await tester.tap(find.text('Replay'));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('onboarding-skip')));
    await tester.pumpAndSettle();
    expect(find.byType(OnboardingScreen), findsNothing);
    expect(find.text('Replay'), findsOneWidget);
  });
}
