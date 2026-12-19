import 'dart:math';

import 'package:flutter_test/flutter_test.dart';
import 'package:money_tracker/core/amount_input.dart';

void main() {
  test('insert and delete at a positioned caret', () {
    final input = AmountInput();
    for (final digit in ['1', '2', '3']) {
      input.press(digit);
    }
    input.moveCursor(1);
    input.press('9');
    expect(input.text, '1923');
    expect(input.cursor, 2);
    input.press('backspace');
    expect(input.text, '123');
    expect(input.cursor, 1);
    input.moveCursor(0);
    input.press('backspace');
    expect(input.text, '123');
    input.press('4');
    expect(input.text, '4123');
  });
  test('decimal precision checks the whole candidate without losing caret', () {
    final input = AmountInput();
    for (final digit in ['1', '.', '2', '3']) {
      input.press(digit);
    }
    input.moveCursor(1);
    input.press('9');
    expect(input.text, '19.23');
    expect(input.minor, 1923);
    input.moveCursor(5);
    input.press('4');
    expect(input.text, '19.23');
    expect(input.cursor, 5);
    expect(input.message, contains('two decimal places'));
    input.press('.');
    expect(input.text, '19.23');
    expect(input.cursor, 5);
  });
  test('clear and deleting the last digit reset the empty cursor', () {
    final input = AmountInput();
    input.press('7');
    input.press('backspace');
    expect(input.text, '0');
    expect(input.cursor, 0);
    input.press('.');
    input.press('5');
    expect(input.text, '0.5');
    expect(input.minor, 50);
    input.clear();
    expect(input.cursor, 0);
    expect(input.minor, isNull);
  });
  test('randomized caret edits preserve input invariants', () {
    final random = Random(74);
    final input = AmountInput();
    final syntax = RegExp(r'^\d+(\.\d{0,2})?$');
    const keys = [
      '0',
      '1',
      '2',
      '3',
      '4',
      '5',
      '6',
      '7',
      '8',
      '9',
      '.',
      'backspace',
      'C',
    ];
    for (var i = 0; i < 20000; i++) {
      if (random.nextBool()) {
        input.moveCursor(random.nextInt(input.text.length + 3) - 1);
      }
      input.press(keys[random.nextInt(keys.length)]);
      expect(syntax.hasMatch(input.text), isTrue);
      expect(input.text.replaceAll('.', '').length, lessThanOrEqualTo(15));
      expect(
        input.cursor,
        inInclusiveRange(0, input.text == '0' ? 0 : input.text.length),
      );
    }
  });
}
