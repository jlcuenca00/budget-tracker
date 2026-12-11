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
  await tester.tap(find.byTooltip('More'));
  await tester.pumpAndSettle();
}

Future<void> chooseWallet(WidgetTester tester, String id) async {
  await tester.tap(find.byKey(const ValueKey('wallet-selector')));
  await tester.pumpAndSettle();
  await tester.tap(find.byKey(ValueKey('pay-$id')));
  await tester.tap(find.byKey(const ValueKey('close-entry-details')));
  await tester.pumpAndSettle();
}
