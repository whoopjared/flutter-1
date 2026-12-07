import 'package:flutter/foundation.dart';

enum CalcOperator {
  divide('÷'),
  multiply('×'),
  subtract('−'),
  add('+');

  const CalcOperator(this.symbol);
  final String symbol;
}

class CalculationEntry {
  const CalculationEntry({
    required this.expression,
    required this.result,
    required this.numericValue,
  });

  final String expression;
  final String result;
  final double numericValue;
}

/// 1:1 Apple Calculator state machine:
/// - Operator precedence (× and ÷ bind tighter than + and −)
/// - Active operator highlight while awaiting next operand
/// - AC / C contextual clear behavior
/// - Repeated '=' repeats the last binary operation
/// - Contextual '%' (relative to base for +/−, divide by 100 otherwise)
/// - Live thousands grouping and Apple-style Error / scientific formatting
class CalculatorEngine extends ChangeNotifier {
  static const int _maxInputDigits = 9;

  String _inputBuffer = '0';
  double _currentValue = 0;
  bool _isTyping = false;
  bool _hasError = false;

  // Two-level precedence accumulator:
  // pendingAddValue [pendingAddOp] (pendingMulValue [pendingMulOp] currentValue)
  double? _pendingAddValue;
  CalcOperator? _pendingAddOp;
  double? _pendingMulValue;
  CalcOperator? _pendingMulOp;

  // Which operator button is currently highlighted (white bg / orange symbol).
  CalcOperator? _activeOperator;

  // For repeated '=' presses.
  CalcOperator? _lastOperator;
  double? _lastOperand;

  // Subtle expression trail shown above the main number (iOS 18 style).
  String _expressionTrail = '';
  String _buildingExpression = '';

  final List<CalculationEntry> _history = [];

  bool get hasError => _hasError;
  CalcOperator? get activeOperator => _activeOperator;
  String get expressionTrail => _expressionTrail;
  List<CalculationEntry> get history => List.unmodifiable(_history);

  /// Shows 'C' when the user has entered a non-zero input or errored, otherwise 'AC'.
  String get clearLabel {
    if (_hasError) return 'AC';
    if (_isTyping && (_inputBuffer != '0' || _inputBuffer.contains('.'))) {
      return 'C';
    }
    if (!_isTyping &&
        _currentValue != 0 &&
        (_pendingAddOp != null || _pendingMulOp != null) &&
        _activeOperator == null) {
      return 'C';
    }
    return 'AC';
  }

  bool get canBackspace => _isTyping && !_hasError;

  String get formattedDisplay {
    if (_hasError) return 'Error';
    if (_isTyping) {
      return _formatInputBuffer(_inputBuffer);
    }
    return formatAppleNumber(_currentValue);
  }

  String get rawCopyValue {
    if (_hasError) return 'Error';
    if (_isTyping) return _inputBuffer;
    return formatAppleNumber(_currentValue, withGrouping: false);
  }

  void inputDigit(String digit) {
    if (_hasError) {
      _resetAllState();
    }

    if (!_isTyping) {
      if (_pendingAddOp == null && _pendingMulOp == null) {
        _expressionTrail = '';
        _buildingExpression = '';
      }
      _inputBuffer = digit;
      _isTyping = true;
      _activeOperator = null;
    } else {
      final digitCount = _inputBuffer.replaceAll(RegExp(r'[^0-9]'), '').length;
      if (digitCount >= _maxInputDigits) return;

      if (_inputBuffer == '0') {
        _inputBuffer = digit;
      } else if (_inputBuffer == '-0') {
        _inputBuffer = '-$digit';
      } else {
        _inputBuffer += digit;
      }
    }

    _currentValue = double.tryParse(_inputBuffer) ?? 0;
    notifyListeners();
  }

  void inputDecimal() {
    if (_hasError) {
      _resetAllState();
    }

    if (!_isTyping) {
      if (_pendingAddOp == null && _pendingMulOp == null) {
        _expressionTrail = '';
        _buildingExpression = '';
      }
      _inputBuffer = '0.';
      _isTyping = true;
      _activeOperator = null;
      _currentValue = 0;
      notifyListeners();
      return;
    }

    if (_inputBuffer.contains('.')) return;

    _inputBuffer += '.';
    notifyListeners();
  }

  void inputOperator(CalcOperator op) {
    if (_hasError) return;

    // If user switches operator before typing next operand:
    if (_activeOperator != null && !_isTyping) {
      final prevIsHigh = _activeOperator == CalcOperator.multiply ||
          _activeOperator == CalcOperator.divide;
      final nextIsHigh =
          op == CalcOperator.multiply || op == CalcOperator.divide;

      if (prevIsHigh && !nextIsHigh) {
        // Collapsing a pending mul/div into add/sub.
        if (_pendingMulValue != null) {
          final collapsed = _pendingMulValue!;
          _pendingMulValue = null;
          _pendingMulOp = null;
          if (_pendingAddOp != null && _pendingAddValue != null) {
            final res = _apply(_pendingAddValue!, collapsed, _pendingAddOp!);
            if (!_setIfValid(res)) return;
            _pendingAddValue = res;
          } else {
            _pendingAddValue = collapsed;
            _currentValue = collapsed;
          }
        }
        _pendingAddOp = op;
      } else if (!prevIsHigh && nextIsHigh) {
        // Switching from add/sub to mul/div on the same operand.
        _pendingMulValue = _currentValue;
        _pendingMulOp = op;
        if (_pendingAddOp != null && _pendingAddValue == _currentValue) {
          _pendingAddOp = null;
          _pendingAddValue = null;
        }
      } else if (nextIsHigh) {
        _pendingMulOp = op;
      } else {
        _pendingAddOp = op;
      }

      _activeOperator = op;
      if (_buildingExpression.isNotEmpty) {
        _buildingExpression =
            '${_buildingExpression.substring(0, _buildingExpression.length - 1)}${op.symbol}';
      }
      notifyListeners();
      return;
    }

    final enteredText = formatAppleNumber(_currentValue);
    if (_buildingExpression.isEmpty) {
      _buildingExpression = '$enteredText ${op.symbol}';
    } else {
      _buildingExpression = '$_buildingExpression $enteredText ${op.symbol}';
    }

    final isHighPrecedence =
        op == CalcOperator.multiply || op == CalcOperator.divide;

    if (isHighPrecedence) {
      if (_pendingMulOp != null && _pendingMulValue != null) {
        final res = _apply(_pendingMulValue!, _currentValue, _pendingMulOp!);
        if (!_setIfValid(res)) return;
        _pendingMulValue = res;
      } else {
        _pendingMulValue = _currentValue;
      }
      _pendingMulOp = op;
    } else {
      var term = _currentValue;
      if (_pendingMulOp != null && _pendingMulValue != null) {
        term = _apply(_pendingMulValue!, term, _pendingMulOp!);
        if (!_setIfValid(term)) return;
        _pendingMulValue = null;
        _pendingMulOp = null;
      }

      if (_pendingAddOp != null && _pendingAddValue != null) {
        final res = _apply(_pendingAddValue!, term, _pendingAddOp!);
        if (!_setIfValid(res)) return;
        _pendingAddValue = res;
      } else {
        _pendingAddValue = term;
        _currentValue = term;
      }
      _pendingAddOp = op;
    }

    _isTyping = false;
    _activeOperator = op;
    _lastOperator = null;
    _lastOperand = null;
    notifyListeners();
  }

  void evaluate() {
    if (_hasError) return;

    // Repeated '=' repeats the last binary operation.
    if (_pendingAddOp == null &&
        _pendingMulOp == null &&
        _lastOperator != null &&
        _lastOperand != null) {
      final leftText = formatAppleNumber(_currentValue);
      final rightText = formatAppleNumber(_lastOperand!);
      final expr = '$leftText ${_lastOperator!.symbol} $rightText';

      final res = _apply(_currentValue, _lastOperand!, _lastOperator!);
      if (!_setIfValid(res)) return;

      _recordCalculation(expr, res);
      _isTyping = false;
      _activeOperator = null;
      notifyListeners();
      return;
    }

    if (_pendingAddOp == null && _pendingMulOp == null) {
      _isTyping = false;
      notifyListeners();
      return;
    }

    final rightValue = _currentValue;
    final rightText = formatAppleNumber(rightValue);
    final expr = _buildingExpression.isEmpty
        ? rightText
        : '$_buildingExpression $rightText';

    CalcOperator? repeatOp;
    double? repeatVal;

    var result = rightValue;
    if (_pendingMulOp != null && _pendingMulValue != null) {
      repeatOp = _pendingMulOp;
      repeatVal = rightValue;
      result = _apply(_pendingMulValue!, result, _pendingMulOp!);
      if (!_setIfValid(result)) return;
    }

    if (_pendingAddOp != null && _pendingAddValue != null) {
      repeatOp ??= _pendingAddOp;
      repeatVal ??= result;
      result = _apply(_pendingAddValue!, result, _pendingAddOp!);
      if (!_setIfValid(result)) return;
    }

    _pendingAddValue = null;
    _pendingAddOp = null;
    _pendingMulValue = null;
    _pendingMulOp = null;
    _activeOperator = null;
    _isTyping = false;
    _buildingExpression = '';
    _lastOperator = repeatOp;
    _lastOperand = repeatVal;

    _recordCalculation(expr, result);
    notifyListeners();
  }

  void toggleSign() {
    if (_hasError) return;

    if (!_isTyping && _activeOperator != null) {
      // Starting a negative entry after selecting an operator (Apple behavior: shows -0).
      _inputBuffer = '-0';
      _isTyping = true;
      _currentValue = 0;
      _activeOperator = null;
      notifyListeners();
      return;
    }

    if (_isTyping) {
      if (_inputBuffer.startsWith('-')) {
        _inputBuffer = _inputBuffer.substring(1);
      } else {
        _inputBuffer = '-$_inputBuffer';
      }
      _currentValue = double.tryParse(_inputBuffer) ?? 0;
    } else {
      if (_currentValue != 0) {
        _currentValue = -_currentValue;
      }
    }
    notifyListeners();
  }

  void applyPercent() {
    if (_hasError) return;

    double result;
    // When adding or subtracting with a pending base value, % is relative to base (e.g. 200 + 10% = 200 + 20).
    if (_pendingMulOp == null &&
        _pendingAddOp != null &&
        _pendingAddValue != null) {
      result = _pendingAddValue! * (_currentValue / 100.0);
    } else {
      result = _currentValue / 100.0;
    }

    if (!_setIfValid(result)) return;
    _isTyping = false;
    _inputBuffer = formatAppleNumber(result, withGrouping: false);
    notifyListeners();
  }

  void backspace() {
    if (_hasError) {
      clearAll();
      return;
    }
    if (!_isTyping) return;

    if (_inputBuffer.length <= 1 ||
        (_inputBuffer.length == 2 && _inputBuffer.startsWith('-'))) {
      _inputBuffer = '0';
      _currentValue = 0;
    } else {
      _inputBuffer = _inputBuffer.substring(0, _inputBuffer.length - 1);
      _currentValue = double.tryParse(_inputBuffer) ?? 0;
    }
    notifyListeners();
  }

  /// Contextual Apple AC/C button behavior.
  void clear() {
    if (clearLabel == 'C') {
      _inputBuffer = '0';
      _currentValue = 0;
      _isTyping = false;
      // Restore operator highlight if an operator is pending.
      _activeOperator = _pendingMulOp ?? _pendingAddOp;
      notifyListeners();
    } else {
      clearAll();
    }
  }

  void clearAll() {
    _resetAllState();
    notifyListeners();
  }

  void recallHistory(CalculationEntry entry) {
    _hasError = false;
    _currentValue = entry.numericValue;
    _inputBuffer = formatAppleNumber(entry.numericValue, withGrouping: false);
    _isTyping = true;
    _activeOperator = null;
    if (_pendingAddOp == null && _pendingMulOp == null) {
      _expressionTrail = entry.expression;
    }
    notifyListeners();
  }

  void clearHistory() {
    _history.clear();
    notifyListeners();
  }

  void _resetAllState() {
    _inputBuffer = '0';
    _currentValue = 0;
    _isTyping = false;
    _hasError = false;
    _pendingAddValue = null;
    _pendingAddOp = null;
    _pendingMulValue = null;
    _pendingMulOp = null;
    _activeOperator = null;
    _lastOperator = null;
    _lastOperand = null;
    _expressionTrail = '';
    _buildingExpression = '';
  }

  void _recordCalculation(String expr, double result) {
    final formatted = formatAppleNumber(result);
    _expressionTrail = expr;
    _history.insert(
      0,
      CalculationEntry(
        expression: expr,
        result: formatted,
        numericValue: result,
      ),
    );
    if (_history.length > 50) {
      _history.removeLast();
    }
  }

  bool _setIfValid(double value) {
    if (value.isNaN || value.isInfinite) {
      _resetAllState();
      _hasError = true;
      notifyListeners();
      return false;
    }
    _currentValue = value == 0 ? 0 : value;
    return true;
  }

  double _apply(double a, double b, CalcOperator op) {
    return switch (op) {
      CalcOperator.add => a + b,
      CalcOperator.subtract => a - b,
      CalcOperator.multiply => a * b,
      CalcOperator.divide => b == 0 ? double.nan : a / b,
    };
  }

  static String _formatInputBuffer(String buffer) {
    final negative = buffer.startsWith('-');
    final unsigned = negative ? buffer.substring(1) : buffer;
    final parts = unsigned.split('.');
    final intGrouped = _addThousandsSeparators(parts[0]);
    final prefix = negative ? '-' : '';
    if (parts.length == 2) {
      return '$prefix$intGrouped.${parts[1]}';
    }
    return '$prefix$intGrouped';
  }

  static String formatAppleNumber(double value, {bool withGrouping = true}) {
    if (value.isNaN || value.isInfinite) return 'Error';
    if (value == 0 || value.abs() < 1e-15) return '0';

    final abs = value.abs();
    // Apple iOS Calculator switches to scientific notation at >= 1e9 or very small decimals.
    if (abs >= 1e9 || (abs < 1e-7 && abs > 0)) {
      final exp = value.toStringAsExponential(5);
      final cleaned = exp
          .replaceFirst(RegExp(r'\.?0+e'), 'e')
          .replaceFirst('e+', 'e');
      return cleaned;
    }

    // Eliminate IEEE-754 dust (e.g. 0.1 + 0.2 -> 0.3).
    final precise = double.parse(value.toStringAsPrecision(9));
    var text = precise.toString();
    if (text.contains('e') || text.contains('E')) {
      return text.replaceFirst('e+', 'e');
    }

    if (text.contains('.')) {
      text = text.replaceFirst(RegExp(r'0+$'), '');
      text = text.replaceFirst(RegExp(r'\.$'), '');
    }
    if (text == '-0') return '0';

    if (!withGrouping) return text;

    final negative = text.startsWith('-');
    final unsigned = negative ? text.substring(1) : text;
    final parts = unsigned.split('.');
    final groupedInt = _addThousandsSeparators(parts[0]);
    final prefix = negative ? '-' : '';
    if (parts.length == 2) {
      return '$prefix$groupedInt.${parts[1]}';
    }
    return '$prefix$groupedInt';
  }

  static String _addThousandsSeparators(String digits) {
    if (digits.length <= 3) return digits;
    final buffer = StringBuffer();
    final mod = digits.length % 3;
    for (int i = 0; i < digits.length; i++) {
      if (i > 0 && (i - mod) % 3 == 0) {
        buffer.write(',');
      }
      buffer.write(digits[i]);
    }
    return buffer.toString();
  }
}
