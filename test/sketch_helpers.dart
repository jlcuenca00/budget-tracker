import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';

Future<void> openHistory(WidgetTester tester) async {
  final handle = find.byKey(const ValueKey('history-handle'));
  await tester.ensureVisible(handle);
  await tester.drag(handle, const Offset(0, 340));
  await tester.pumpAndSettle();
}

Future<void> openSetup(WidgetTester tester) async {
  await openHistory(tester);
  await tester.tap(find.byTooltip('Settings'));
  await tester.pumpAndSettle();
}

Future<void> chooseWallet(WidgetTester tester, String id) async {
  final empty = tester
      .widget<Text>(find.byKey(const ValueKey('keypad-amount')))
      .data!
      .isEmpty;
  if (empty) {
    await tester.tap(find.byKey(const ValueKey('key-.')));
    await tester.pumpAndSettle();
  }
  await tester.tap(find.byKey(const ValueKey('wallet-selector')));
  await tester.pumpAndSettle();
  await tester.tap(find.byKey(ValueKey('pay-$id')));
  await tester.pumpAndSettle();
  await tester.tap(find.byKey(const ValueKey('close-wallet-picker')));
  await tester.pumpAndSettle();
  if (empty) {
    await tester.tap(find.byKey(const ValueKey('key-backspace')));
    await tester.pumpAndSettle();
  }
}

Future<void> closeHistory(WidgetTester tester) async {
  await tester.drag(
    find.byKey(const ValueKey('history-handle')),
    const Offset(0, -600),
  );
  await tester.pumpAndSettle();
}

Future<void> chooseType(WidgetTester tester, String kind) async {
  final control = find.byKey(const ValueKey('keypad-edit-type'));
  if (kind != 'transfer') {
    final label = kind == 'expense' ? 'Expense' : 'Income';
    if (find.byTooltip('Type: $label').evaluate().isEmpty) {
      await tester.tap(control);
      await tester.pumpAndSettle();
    }
    return;
  }
  await tester.longPress(control);
  await tester.pumpAndSettle();
  await tester.tap(find.byKey(const ValueKey('close-entry-type')));
  await tester.pumpAndSettle();
}
