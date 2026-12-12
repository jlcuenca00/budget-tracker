import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:money_tracker/app/providers.dart';
import 'package:money_tracker/features/ledger/data/ledger_repository.dart';
import 'package:money_tracker/features/ledger/presentation/insights_panel.dart';

void main() {
  for (final brightness in Brightness.values) {
    testWidgets(
      'Insights fits narrow large text in $brightness and dismisses',
      (tester) async {
        tester.view.physicalSize = const Size(320, 720);
        tester.view.devicePixelRatio = 1;
        addTearDown(tester.view.resetPhysicalSize);
        addTearDown(tester.view.resetDevicePixelRatio);
        await tester.pumpWidget(
          ProviderScope(
            overrides: [
              ledgerProvider.overrideWith(
                (ref) => Stream.value(const LedgerSnapshot([], [], [], [])),
              ),
            ],
            child: MaterialApp(
              theme: ThemeData(brightness: brightness),
              builder: (context, child) => MediaQuery(
                data: MediaQuery.of(context).copyWith(
                  textScaler: TextScaler.linear(2),
                  disableAnimations: true,
                ),
                child: child!,
              ),
              home: Scaffold(
                body: Builder(
                  builder: (context) => TextButton(
                    onPressed: () => showInsightsSheet(context),
                    child: const Text('Open'),
                  ),
                ),
              ),
            ),
          ),
        );
        await tester.tap(find.text('Open'));
        await tester.pumpAndSettle();
        final sheet = find.byKey(const ValueKey('insights-sheet'));
        expect(sheet, findsOneWidget);
        expect(tester.getRect(sheet).top, greaterThan(0));
        expect(find.byTooltip('Add transaction'), findsNothing);
        expect(find.byTooltip('Settings'), findsNothing);
        await tester.drag(sheet, const Offset(0, -250));
        await tester.pumpAndSettle();
        expect(tester.takeException(), isNull);
        await tester.binding.handlePopRoute();
        await tester.pumpAndSettle();
        expect(sheet, findsNothing);
        await tester.tap(find.text('Open'));
        await tester.pumpAndSettle();
        await tester.tapAt(const Offset(5, 30));
        await tester.pumpAndSettle();
        expect(sheet, findsNothing);
      },
    );
  }
}
