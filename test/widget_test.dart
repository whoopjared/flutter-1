import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import 'package:flutter_application_1/calculator_engine.dart';
import 'package:flutter_application_1/main.dart';

void main() {
  group('CalculatorEngine (Apple 1:1 behavior)', () {
    test('respects operator precedence (2 + 3 × 4 = 14)', () {
      final calc = CalculatorEngine();
      calc.inputDigit('2');
      calc.inputOperator(CalcOperator.add);
      calc.inputDigit('3');
      calc.inputOperator(CalcOperator.multiply);
      expect(calc.activeOperator, CalcOperator.multiply);
      calc.inputDigit('4');
      calc.evaluate();
      expect(calc.formattedDisplay, '14');
    });

    test('repeats last operation on repeated equals (5 + 3 = 8 = 11 = 14)', () {
      final calc = CalculatorEngine();
      calc.inputDigit('5');
      calc.inputOperator(CalcOperator.add);
      calc.inputDigit('3');
      calc.evaluate();
      expect(calc.formattedDisplay, '8');
      calc.evaluate();
      expect(calc.formattedDisplay, '11');
      calc.evaluate();
      expect(calc.formattedDisplay, '14');
    });

    test('avoids floating point noise (0.1 + 0.2 = 0.3)', () {
      final calc = CalculatorEngine();
      calc.inputDigit('0');
      calc.inputDecimal();
      calc.inputDigit('1');
      calc.inputOperator(CalcOperator.add);
      calc.inputDigit('0');
      calc.inputDecimal();
      calc.inputDigit('2');
      calc.evaluate();
      expect(calc.formattedDisplay, '0.3');
    });

    test('formats thousands separators live', () {
      final calc = CalculatorEngine();
      for (final d in ['1', '2', '3', '4', '5', '6', '7']) {
        calc.inputDigit(d);
      }
      expect(calc.formattedDisplay, '1,234,567');
    });

    test('handles contextual percentage (200 + 10% = 220)', () {
      final calc = CalculatorEngine();
      calc.inputDigit('2');
      calc.inputDigit('0');
      calc.inputDigit('0');
      calc.inputOperator(CalcOperator.add);
      calc.inputDigit('1');
      calc.inputDigit('0');
      calc.applyPercent();
      expect(calc.formattedDisplay, '20');
      calc.evaluate();
      expect(calc.formattedDisplay, '220');
    });

    test('shows Error on division by zero and recovers cleanly', () {
      final calc = CalculatorEngine();
      calc.inputDigit('9');
      calc.inputOperator(CalcOperator.divide);
      calc.inputDigit('0');
      calc.evaluate();
      expect(calc.formattedDisplay, 'Error');
      expect(calc.hasError, isTrue);

      calc.inputDigit('7');
      expect(calc.hasError, isFalse);
      expect(calc.formattedDisplay, '7');
    });

    test('contextual AC / C preserves pending operator on first tap', () {
      final calc = CalculatorEngine();
      calc.inputDigit('8');
      calc.inputOperator(CalcOperator.add);
      calc.inputDigit('5');
      expect(calc.clearLabel, 'C');

      calc.clear(); // clears 5, keeps 8 +
      expect(calc.formattedDisplay, '0');
      expect(calc.clearLabel, 'AC');
      expect(calc.activeOperator, CalcOperator.add);

      calc.inputDigit('2');
      calc.evaluate();
      expect(calc.formattedDisplay, '10');
    });
  });

  testWidgets('AppleCalculatorApp performs calculation and records history',
      (WidgetTester tester) async {
    await tester.pumpWidget(const AppleCalculatorApp());

    expect(
      tester.widget<Text>(find.byKey(const Key('calculator_display'))).data,
      '0',
    );

    await tester.tap(find.byKey(const Key('btn_7')));
    await tester.pump();
    await tester.tap(find.byKey(const Key('btn_multiply')));
    await tester.pump();
    await tester.tap(find.byKey(const Key('btn_6')));
    await tester.pump();
    await tester.tap(find.byKey(const Key('btn_equals')));
    await tester.pump();

    expect(
      tester.widget<Text>(find.byKey(const Key('calculator_display'))).data,
      '42',
    );

    // Open history sheet and verify calculation is recorded.
    await tester.tap(find.byKey(const Key('history_button')));
    await tester.pumpAndSettle();
    expect(find.text('History'), findsOneWidget);
    expect(find.text('7 × 6'), findsWidgets);
  });
}
