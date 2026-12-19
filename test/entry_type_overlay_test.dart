import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:money_tracker/features/ledger/data/database.dart';
import 'package:money_tracker/features/ledger/domain/ledger.dart';
import 'package:money_tracker/features/ledger/presentation/entry_details_overlay.dart';

void main() {
  testWidgets(
    'type panel expands from a left icon and keeps transfer wallets distinct',
    (tester) async {
      tester.view.physicalSize = const Size(393, 850);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);
      final anchor = GlobalKey();
      var kind = EntryKind.expense;
      String? source = 'cash', destination = 'maya';
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: Builder(
              builder: (context) => Align(
                alignment: Alignment.bottomLeft,
                child: Padding(
                  padding: const EdgeInsets.fromLTRB(24, 0, 0, 300),
                  child: SizedBox.square(
                    key: anchor,
                    dimension: 64,
                    child: IconButton(
                      key: const ValueKey('open-type'),
                      icon: const Text('−'),
                      onPressed: () {
                        final box =
                            anchor.currentContext!.findRenderObject()!
                                as RenderBox;
                        showEntryTypeOverlay(
                          context: context,
                          anchor: box.localToGlobal(Offset.zero) & box.size,
                          accent: Theme.of(context)
                              .colorScheme
                              .primaryContainer,
                          kind: kind,
                          sourceId: source,
                          destinationId: destination,
                          wallets: const [
                            Wallet(
                              id: 'cash',
                              name: 'Cash',
                              currency: 'PHP',
                              archived: 0,
                            ),
                            Wallet(
                              id: 'maya',
                              name: 'Maya',
                              currency: 'PHP',
                              archived: 0,
                            ),
                          ],
                          onKind: (value) => kind = value,
                          onSource: (value) => source = value,
                          onDestination: (value) => destination = value,
                        );
                      },
                    ),
                  ),
                ),
              ),
            ),
          ),
        ),
      );
      await tester.tap(find.byKey(const ValueKey('open-type')));
      await tester.pumpAndSettle();
      expect(
        tester.getRect(find.byKey(const ValueKey('entry-type-panel'))).width,
        greaterThan(280),
      );
      await tester.tap(find.byKey(const ValueKey('type-transfer')));
      await tester.pumpAndSettle();
      expect(kind, EntryKind.transfer);
      expect(find.text('From wallet'), findsOneWidget);
      expect(find.text('To wallet'), findsOneWidget);
      expect(find.byKey(const ValueKey('to-cash')), findsNothing);
      final from = find.byKey(const ValueKey('from-maya'));
      await tester.ensureVisible(from);
      await tester.tap(from);
      await tester.pumpAndSettle();
      expect(source, 'maya');
      expect(destination, isNull);
      expect(find.byKey(const ValueKey('to-maya')), findsNothing);
      final to = find.byKey(const ValueKey('to-cash'));
      await tester.ensureVisible(to);
      await tester.tap(to);
      await tester.pumpAndSettle();
      expect(destination, 'cash');
      final income = find.byKey(const ValueKey('type-income'));
      await tester.ensureVisible(income);
      await tester.tap(income);
      await tester.pumpAndSettle();
      expect(kind, EntryKind.income);
      expect(find.text('From wallet'), findsNothing);
      expect(find.text('To wallet'), findsNothing);
      for (final chip in tester.widgetList<ChoiceChip>(
        find.byType(ChoiceChip),
      )) {
        expect(chip.showCheckmark, isFalse);
      }
      await tester.tap(find.byKey(const ValueKey('close-entry-type')));
      for (final step in [20, 40, 40, 40, 40, 40]) {
        await tester.pump(Duration(milliseconds: step));
        final close = find.byKey(const ValueKey('close-entry-type'));
        if (close.evaluate().isEmpty) break;
        final symbols = find.descendant(
          of: close,
          matching: find.byType(TransactionTypeSymbol),
        );
        final crosses = find.descendant(
          of: close,
          matching: find.byIcon(Icons.close),
        );
        expect(
          symbols.evaluate().length + crosses.evaluate().length,
          lessThanOrEqualTo(1),
        );
        if (symbols.evaluate().isNotEmpty) {
          expect(
            tester.widget<TransactionTypeSymbol>(symbols).kind,
            EntryKind.income,
          );
        }
      }
      await tester.pumpAndSettle();
      expect(find.byKey(const ValueKey('entry-type-panel')), findsNothing);
      expect(tester.takeException(), isNull);
    },
  );
}
