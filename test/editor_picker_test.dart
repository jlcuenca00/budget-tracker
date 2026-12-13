import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:money_tracker/features/ledger/presentation/editor_picker.dart';

void main() {
  for (final dark in [false, true]) {
    testWidgets(
      'picker shows selection, applies once and cancellation keeps the draft (dark=$dark)',
      (tester) async {
        var selected = 'cash', changes = 0;
        await tester.pumpWidget(
          MaterialApp(
            theme: ThemeData(
              brightness: dark ? Brightness.dark : Brightness.light,
            ),
            home: Scaffold(
              body: StatefulBuilder(
                builder: (context, setState) => EditorPicker(
                  key: const ValueKey('picker'),
                  label: 'Wallet',
                  value: selected,
                  options: const [
                    EditorPickerOption('cash', 'Cash', Icons.payments_outlined),
                    EditorPickerOption(
                      'bank',
                      'Bank',
                      Icons.account_balance_wallet_outlined,
                    ),
                  ],
                  onChanged: (value) => setState(() {
                    selected = value;
                    changes++;
                  }),
                ),
              ),
            ),
          ),
        );
        await tester.tap(find.byKey(const ValueKey('picker')));
        await tester.pumpAndSettle();
        expect(find.byIcon(Icons.check), findsOneWidget);
        expect(
          find.byKey(const ValueKey('editor-picker-search')),
          findsNothing,
        );
        final bank = find.byKey(const ValueKey('editor-option-bank'));
        expect(tester.getRect(bank).height, greaterThanOrEqualTo(48));
        await tester.tap(bank);
        await tester.pumpAndSettle();
        expect(selected, 'bank');
        expect(changes, 1);
        expect(
          find.byKey(const ValueKey('editor-picker-options')),
          findsNothing,
        );
        await tester.tap(find.byKey(const ValueKey('picker')));
        await tester.pumpAndSettle();
        await tester.binding.handlePopRoute();
        await tester.pumpAndSettle();
        expect(selected, 'bank');
        expect(changes, 1);
        await tester.tap(find.byKey(const ValueKey('picker')));
        await tester.pumpAndSettle();
        await tester.tap(find.byKey(const ValueKey('editor-option-bank')));
        await tester.pumpAndSettle();
        expect(changes, 1);
        expect(tester.takeException(), isNull);
      },
    );
  }
  testWidgets(
    'large category picker searches while keeping No category available',
    (tester) async {
      String? picked;
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: EditorPicker(
              key: const ValueKey('picker'),
              label: 'Category',
              value: 'c0',
              options: [
                const EditorPickerOption(
                  '',
                  'No category',
                  Icons.label_off_outlined,
                ),
                for (var i = 0; i < 12; i++)
                  EditorPickerOption('c$i', 'Category $i', Icons.sell_outlined),
              ],
              onChanged: (value) => picked = value,
            ),
          ),
        ),
      );
      await tester.tap(find.byKey(const ValueKey('picker')));
      await tester.pumpAndSettle();
      await tester.enterText(
        find.byKey(const ValueKey('editor-picker-search')),
        'Category 11',
      );
      await tester.pumpAndSettle();
      expect(find.byKey(const ValueKey('editor-option-c11')), findsOneWidget);
      expect(find.byKey(const ValueKey('editor-option-')), findsOneWidget);
      expect(find.byKey(const ValueKey('editor-option-c0')), findsNothing);
      await tester.tap(find.byKey(const ValueKey('editor-option-')));
      await tester.pumpAndSettle();
      expect(picked, '');
      expect(tester.takeException(), isNull);
    },
  );
}
