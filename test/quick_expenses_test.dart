import 'sketch_helpers.dart';

import 'dart:async';

import 'package:drift/drift.dart' show Value;
import 'package:drift/native.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:money_tracker/app/providers.dart';
import 'package:money_tracker/features/ledger/data/database.dart';
import 'package:money_tracker/features/ledger/data/ledger_repository.dart';
import 'package:money_tracker/main.dart';
import 'package:money_tracker/features/ledger/data/preferences_repository.dart';

void main() {
  testWidgets(
    'one tap records and counts real expenses without save-action circles',
    (tester) async {
      final db = AppDatabase.forTesting(NativeDatabase.memory());
      final ledger = LedgerRepository(db);
      addTearDown(() async {
        await tester.pumpWidget(const SizedBox.shrink());
        await tester.pump(Duration.zero);
        await tester.runAsync(
          () => db.close().timeout(const Duration(seconds: 5)),
        );
      });
