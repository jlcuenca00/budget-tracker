import '../test/sketch_helpers.dart';

// Generate design previews with: flutter test tool/preview_test.dart --update-goldens
import 'dart:io';

import 'package:flutter/foundation.dart' show ValueKey;

import 'package:drift/native.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:money_tracker/app/providers.dart';
import 'package:money_tracker/features/ledger/data/database.dart';
import 'package:money_tracker/features/ledger/data/ledger_repository.dart';
import 'package:money_tracker/features/ledger/domain/ledger.dart';
import 'package:money_tracker/main.dart';
import 'package:money_tracker/features/ledger/data/preferences_repository.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  late AppDatabase db;
  late LedgerSnapshot snapshot;
  setUpAll(() async {
    final root = Platform.environment['FLUTTER_ROOT'];
    if (root != null) {
      final fonts = FontLoader('Roboto');
      fonts.addFont(
        File('$root/bin/cache/artifacts/material_fonts/Roboto-Regular.ttf')
            .readAsBytes()
            .then((b) => ByteData.sublistView(b)),
      );
      await fonts.load();
      final icons = FontLoader('MaterialIcons');
      icons.addFont(
        File(
          '$root/bin/cache/artifacts/material_fonts/MaterialIcons-Regular.otf',
        ).readAsBytes().then((b) => ByteData.sublistView(b)),
      );
      await icons.load();
    }
  });
  setUp(() async {
    db = AppDatabase.forTesting(NativeDatabase.memory());
    final repo = LedgerRepository(db);
    final now = DateTime.now();
    Future<void> entry(
      String title,
      EntryKind kind,
      int amount,
      String wallet,
      String category,
      int day,
    ) async {
      await repo.create(
        EntryDraft(
          title: title,
          kind: kind,
          amount: amount,
          walletId: wallet,
          occurredAt: DateTime(now.year, now.month, day),
          items: [SplitItem(name: title, amount: amount, categoryId: category)],
        ),
      );
    }

    await entry(
      'Monthly allowance',
      EntryKind.income,
      1500000,
      'cash',
      'allowance',
      1,
    );
    await entry(
      'Freelance project',
      EntryKind.income,
      650000,
      'gcash',
      'salary',
      2,
    );
    await entry(
      'Lunch at the corner',
      EntryKind.expense,
      18500,
      'cash',
      'food',
      5,
    );
    await entry(
      'A few things for home',
      EntryKind.expense,
      124500,
      'gcash',
      'shopping',
      4,
    );
    await entry(
      'Coffee & a slow morning',
      EntryKind.expense,
      14500,
      'cash',
      'food',
      4,
    );
    await entry(
      'Ride into town',
      EntryKind.expense,
      6000,
      'cash',
      'transport',
      3,
    );
    await entry('Mobile data', EntryKind.expense, 29900, 'gcash', 'bills', 3);
    await repo.create(
      EntryDraft(
        kind: EntryKind.transfer,
        walletId: 'cash',
        destinationId: 'maya',
        amount: 200000,
        title: 'Set aside in Maya',
        occurredAt: DateTime(now.year, now.month, 2),
      ),
    );
    snapshot = await repo.watch().first;
  });
  tearDown(() => db.close());
  for (final variant in [
    (const Size(390, 844), PreferredTheme.light),
    (const Size(390, 844), PreferredTheme.dark),
    (const Size(320, 740), PreferredTheme.light),
  ]) {
    final (size, theme) = variant;
    testWidgets('audit preview ${size.width} ${theme.name}', (tester) async {
      tester.view.physicalSize = size;
      tester.view.devicePixelRatio = 1;
      tester.view.padding = const FakeViewPadding(top: 32, bottom: 24);
      tester.view.viewPadding = const FakeViewPadding(top: 32, bottom: 24);
      addTearDown(tester.view.resetPadding);
      addTearDown(tester.view.resetViewPadding);
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);
      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            databaseProvider.overrideWithValue(db),
            preferencesProvider.overrideWith(
              (ref) => Stream.value(
                AppPreferences(theme: theme, sound: true, haptics: false),
              ),
            ),
            presetsProvider.overrideWith(
              (ref) => Stream.value([
                const QuickExpensePreset(
                  id: 'parking',
                  name: 'Parking',
                  amount: 500,
                  walletId: 'cash',
                  categoryId: 'transport',
                ),
              ]),
            ),
            ledgerProvider.overrideWith((ref) => Stream.value(snapshot)),
          ],
          child: const MoneyTrackerApp(showOnboarding: false),
        ),
      );
      await tester.pumpAndSettle();
      if (size.width == 390 && theme == PreferredTheme.light) {
        await expectLater(
          find.byType(MoneyTrackerApp),
          matchesGoldenFile('../docs/entry-idle-390-light.png'),
        );
      }
      await tester.tap(find.byKey(const ValueKey('key-6')));
      await tester.pump();
      await tester.tap(find.byKey(const ValueKey('key-7')));
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
      await expectLater(
        find.byType(MoneyTrackerApp),
        matchesGoldenFile(
          '../docs/audit-preview-${size.width.toInt()}-${theme.name}.png',
        ),
      );
      if (size.width == 390 && theme == PreferredTheme.light) {
        final keyPress = await tester.startGesture(
          tester.getCenter(find.byKey(const ValueKey('key-7'))),
        );
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 100));
        await expectLater(
          find.byType(MoneyTrackerApp),
          matchesGoldenFile('../docs/key-pressed-390-light.png'),
        );
        await keyPress.cancel();
        await tester.pumpAndSettle();
        final confirmPress = await tester.startGesture(
          tester.getCenter(find.byKey(const ValueKey('keypad-save'))),
        );
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 100));
        await expectLater(
          find.byType(MoneyTrackerApp),
          matchesGoldenFile('../docs/confirm-soft-390-light.png'),
        );
        await confirmPress.cancel();
        await tester.pumpAndSettle();
        final pulling = await tester.startGesture(
          tester.getCenter(find.byKey(const ValueKey('history-handle'))),
        );
        await pulling.moveBy(const Offset(0, 100));
        await tester.pump();
        await expectLater(
          find.byType(MoneyTrackerApp),
          matchesGoldenFile('../docs/pull-partial-390-light.png'),
        );
        await pulling.moveBy(const Offset(0, 60));
        await tester.pump();
        await expectLater(
          find.byType(MoneyTrackerApp),
          matchesGoldenFile('../docs/pull-history-reveal-390-light.png'),
        );
        await pulling.moveBy(const Offset(0, 160));
        await pulling.up();
        await tester.pumpAndSettle();
        await expectLater(
          find.byType(MoneyTrackerApp),
          matchesGoldenFile('../docs/sketch-history-390-light.png'),
        );
        await closeHistory(tester);
        await tester.pumpAndSettle();
        await tester.tap(find.byTooltip('Category'));
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 70));
        await expectLater(
          find.byType(MoneyTrackerApp),
          matchesGoldenFile('../docs/tag-opening-390-light.png'),
        );
        await tester.pumpAndSettle();
        await expectLater(
          find.byType(MoneyTrackerApp),
          matchesGoldenFile('../docs/sketch-details-390-light.png'),
        );
        await tester.tap(find.byKey(const ValueKey('close-entry-details')));
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 70));
        await expectLater(
          find.byType(MoneyTrackerApp),
          matchesGoldenFile('../docs/tag-closing-390-light.png'),
        );
        await tester.pumpAndSettle();
        await tester.tap(find.byKey(const ValueKey('toggle-entry-mode')));
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 130));
        await expectLater(
          find.byType(MoneyTrackerApp),
          matchesGoldenFile('../docs/mode-transition-390-light.png'),
        );
        await tester.pumpAndSettle();
        await expectLater(
          find.byType(MoneyTrackerApp),
          matchesGoldenFile('../docs/sketch-income-390-light.png'),
        );
        await tester.tap(find.byKey(const ValueKey('keypad-save')));
        await tester.runAsync(
          () => LedgerRepository(db).watch().firstWhere(
            (value) => value.entries.length == snapshot.entries.length + 1,
          ),
        );
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 100));
        await expectLater(
          find.byType(MoneyTrackerApp),
          matchesGoldenFile('../docs/top-save-feedback-390-light.png'),
        );
        await tester.pumpAndSettle();
        await expectLater(
          find.byType(MoneyTrackerApp),
          matchesGoldenFile('../docs/entry-recovery-390-light.png'),
        );
      }
      expect(tester.takeException(), isNull);
    });
  }
}
