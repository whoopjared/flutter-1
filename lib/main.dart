import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import 'calculator_engine.dart';

void main() {
  WidgetsFlutterBinding.ensureInitialized();
  SystemChrome.setSystemUIOverlayStyle(
    const SystemUiOverlayStyle(
      statusBarColor: Colors.transparent,
      statusBarIconBrightness: Brightness.light,
      statusBarBrightness: Brightness.dark,
      systemNavigationBarColor: Colors.black,
      systemNavigationBarIconBrightness: Brightness.light,
    ),
  );
  runApp(const AppleCalculatorApp());
}

class AppleCalculatorApp extends StatelessWidget {
  const AppleCalculatorApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'Calculator',
      debugShowCheckedModeBanner: false,
      theme: ThemeData(
        brightness: Brightness.dark,
        scaffoldBackgroundColor: Colors.black,
        colorScheme: const ColorScheme.dark(
          surface: Colors.black,
          primary: Color(0xFFFF9F0A),
          onPrimary: Colors.white,
          onSurface: Colors.white,
        ),
        useMaterial3: true,
      ),
      home: const AppleCalculatorPage(),
    );
  }
}

class AppleCalculatorPage extends StatefulWidget {
  const AppleCalculatorPage({super.key});

  @override
  State<AppleCalculatorPage> createState() => _AppleCalculatorPageState();
}

class _AppleCalculatorPageState extends State<AppleCalculatorPage> {
  final CalculatorEngine _engine = CalculatorEngine();
  final FocusNode _keyboardFocusNode = FocusNode();

  // Tracks briefly flashed key IDs when pressed via physical keyboard.
  String? _keyboardPressedKey;
  Timer? _flashTimer;
  Timer? _toastTimer;
  String? _toastMessage;

  static const Color _bgBlack = Color(0xFF000000);
  static const Color _utilityGray = Color(0xFFA5A5A5);
  static const Color _utilityGrayPressed = Color(0xFFD9D9D9);
  static const Color _digitGray = Color(0xFF333333);
  static const Color _digitGrayPressed = Color(0xFF737373);
  static const Color _operatorOrange = Color(0xFFFF9F0A);
  static const Color _operatorOrangePressed = Color(0xFFFBC78D);
  static const Color _sheetSurface = Color(0xFF1C1C1E);
  static const Color _secondaryText = Color(0xFF8E8E93);

  @override
  void initState() {
    super.initState();
    _engine.addListener(_onEngineChanged);
  }

  @override
  void dispose() {
    _flashTimer?.cancel();
    _toastTimer?.cancel();
    _engine.removeListener(_onEngineChanged);
    _engine.dispose();
    _keyboardFocusNode.dispose();
    super.dispose();
  }

  void _onEngineChanged() {
    if (mounted) setState(() {});
  }

  void _flashKey(String keyId) {
    _flashTimer?.cancel();
    setState(() => _keyboardPressedKey = keyId);
    _flashTimer = Timer(const Duration(milliseconds: 110), () {
      if (mounted) setState(() => _keyboardPressedKey = null);
    });
  }

  void _showToast(String message) {
    _toastTimer?.cancel();
    setState(() => _toastMessage = message);
    _toastTimer = Timer(const Duration(milliseconds: 1200), () {
      if (mounted) setState(() => _toastMessage = null);
    });
  }

  Future<void> _copyDisplay() async {
    await Clipboard.setData(ClipboardData(text: _engine.rawCopyValue));
    _showToast('Copied');
  }

  KeyEventResult _handleKeyEvent(FocusNode node, KeyEvent event) {
    if (event is! KeyDownEvent && event is! KeyRepeatEvent) {
      return KeyEventResult.ignored;
    }

    final logical = event.logicalKey;
    final isControl = HardwareKeyboard.instance.isControlPressed ||
        HardwareKeyboard.instance.isMetaPressed;

    if (isControl && logical == LogicalKeyboardKey.keyC) {
      _copyDisplay();
      return KeyEventResult.handled;
    }

    if (logical == LogicalKeyboardKey.enter ||
        logical == LogicalKeyboardKey.numpadEnter ||
        event.character == '=') {
      _flashKey('=');
      _engine.evaluate();
      return KeyEventResult.handled;
    }

    if (logical == LogicalKeyboardKey.escape ||
        logical == LogicalKeyboardKey.delete) {
      _flashKey('AC');
      _engine.clearAll();
      return KeyEventResult.handled;
    }

    if (logical == LogicalKeyboardKey.backspace) {
      _engine.backspace();
      return KeyEventResult.handled;
    }

    final char = event.character;
    if (char != null && char.length == 1) {
      if (char.codeUnitAt(0) >= 48 && char.codeUnitAt(0) <= 57) {
        _flashKey(char);
        _engine.inputDigit(char);
        return KeyEventResult.handled;
      }
      switch (char) {
        case '.':
        case ',':
          _flashKey('.');
          _engine.inputDecimal();
          return KeyEventResult.handled;
        case '+':
          _flashKey('+');
          _engine.inputOperator(CalcOperator.add);
          return KeyEventResult.handled;
        case '-':
          _flashKey('−');
          _engine.inputOperator(CalcOperator.subtract);
          return KeyEventResult.handled;
        case '*':
        case 'x':
        case 'X':
          _flashKey('×');
          _engine.inputOperator(CalcOperator.multiply);
          return KeyEventResult.handled;
        case '/':
          _flashKey('÷');
          _engine.inputOperator(CalcOperator.divide);
          return KeyEventResult.handled;
        case '%':
          _flashKey('%');
          _engine.applyPercent();
          return KeyEventResult.handled;
        case 'c':
        case 'C':
          _flashKey('AC');
          _engine.clear();
          return KeyEventResult.handled;
      }
    }

    // Fallback for numpad keys where event.character may be null on some platforms.
    final numpadDigit = _numpadDigit(logical);
    if (numpadDigit != null) {
      _flashKey(numpadDigit);
      _engine.inputDigit(numpadDigit);
      return KeyEventResult.handled;
    }

    if (logical == LogicalKeyboardKey.numpadDecimal) {
      _flashKey('.');
      _engine.inputDecimal();
      return KeyEventResult.handled;
    }
    if (logical == LogicalKeyboardKey.numpadAdd) {
      _flashKey('+');
      _engine.inputOperator(CalcOperator.add);
      return KeyEventResult.handled;
    }
    if (logical == LogicalKeyboardKey.numpadSubtract) {
      _flashKey('−');
      _engine.inputOperator(CalcOperator.subtract);
      return KeyEventResult.handled;
    }
    if (logical == LogicalKeyboardKey.numpadMultiply) {
      _flashKey('×');
      _engine.inputOperator(CalcOperator.multiply);
      return KeyEventResult.handled;
    }
    if (logical == LogicalKeyboardKey.numpadDivide) {
      _flashKey('÷');
      _engine.inputOperator(CalcOperator.divide);
      return KeyEventResult.handled;
    }

    return KeyEventResult.ignored;
  }

  String? _numpadDigit(LogicalKeyboardKey key) {
    if (key == LogicalKeyboardKey.numpad0) return '0';
    if (key == LogicalKeyboardKey.numpad1) return '1';
    if (key == LogicalKeyboardKey.numpad2) return '2';
    if (key == LogicalKeyboardKey.numpad3) return '3';
    if (key == LogicalKeyboardKey.numpad4) return '4';
    if (key == LogicalKeyboardKey.numpad5) return '5';
    if (key == LogicalKeyboardKey.numpad6) return '6';
    if (key == LogicalKeyboardKey.numpad7) return '7';
    if (key == LogicalKeyboardKey.numpad8) return '8';
    if (key == LogicalKeyboardKey.numpad9) return '9';
    return null;
  }

  void _openHistorySheet() {
    showModalBottomSheet<void>(
      context: context,
      backgroundColor: _sheetSurface,
      isScrollControlled: true,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
      ),
      builder: (sheetContext) {
        return AnimatedBuilder(
          animation: _engine,
          builder: (context, _) {
            final entries = _engine.history;
            return SafeArea(
              top: false,
              child: ConstrainedBox(
                constraints: BoxConstraints(
                  maxHeight: MediaQuery.sizeOf(context).height * 0.65,
                  minHeight: 240,
                ),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    const SizedBox(height: 10),
                    Container(
                      width: 36,
                      height: 4,
                      decoration: BoxDecoration(
                        color: const Color(0xFF48484A),
                        borderRadius: BorderRadius.circular(2),
                      ),
                    ),
                    Padding(
                      padding: const EdgeInsets.fromLTRB(20, 14, 12, 10),
                      child: Row(
                        children: [
                          const Text(
                            'History',
                            style: TextStyle(
                              color: Colors.white,
                              fontSize: 20,
                              fontWeight: FontWeight.w600,
                              letterSpacing: -0.3,
                            ),
                          ),
                          const Spacer(),
                          if (entries.isNotEmpty)
                            TextButton(
                              onPressed: _engine.clearHistory,
                              child: const Text(
                                'Clear',
                                style: TextStyle(
                                  color: _operatorOrange,
                                  fontSize: 16,
                                  fontWeight: FontWeight.w500,
                                ),
                              ),
                            ),
                          IconButton(
                            tooltip: 'Close History',
                            onPressed: () => Navigator.of(sheetContext).pop(),
                            icon: const Icon(
                              Icons.close_rounded,
                              color: _secondaryText,
                              size: 22,
                            ),
                          ),
                        ],
                      ),
                    ),
                    const Divider(height: 1, color: Color(0xFF2C2C2E)),
                    if (entries.isEmpty)
                      const Padding(
                        padding: EdgeInsets.symmetric(
                          horizontal: 24,
                          vertical: 48,
                        ),
                        child: Column(
                          children: [
                            Icon(
                              Icons.history_rounded,
                              color: Color(0xFF48484A),
                              size: 36,
                            ),
                            SizedBox(height: 12),
                            Text(
                              'No History',
                              style: TextStyle(
                                color: Colors.white,
                                fontSize: 17,
                                fontWeight: FontWeight.w500,
                              ),
                            ),
                            SizedBox(height: 4),
                            Text(
                              'Completed calculations will appear here.',
                              style: TextStyle(
                                color: _secondaryText,
                                fontSize: 14,
                              ),
                            ),
                          ],
                        ),
                      )
                    else
                      Flexible(
                        child: ListView.separated(
                          shrinkWrap: true,
                          padding: const EdgeInsets.symmetric(vertical: 8),
                          itemCount: entries.length,
                          separatorBuilder: (_, _) => const Divider(
                            height: 1,
                            indent: 20,
                            endIndent: 20,
                            color: Color(0xFF2C2C2E),
                          ),
                          itemBuilder: (context, index) {
                            final item = entries[index];
                            return InkWell(
                              onTap: () {
                                _engine.recallHistory(item);
                                Navigator.of(sheetContext).pop();
                              },
                              child: Padding(
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 20,
                                  vertical: 14,
                                ),
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.end,
                                  children: [
                                    Text(
                                      item.expression,
                                      style: const TextStyle(
                                        color: _secondaryText,
                                        fontSize: 15,
                                        fontFeatures: [
                                          FontFeature.tabularFigures(),
                                        ],
                                      ),
                                    ),
                                    const SizedBox(height: 2),
                                    Text(
                                      item.result,
                                      style: const TextStyle(
                                        color: Colors.white,
                                        fontSize: 24,
                                        fontWeight: FontWeight.w400,
                                        fontFeatures: [
                                          FontFeature.tabularFigures(),
                                        ],
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                            );
                          },
                        ),
                      ),
                  ],
                ),
              ),
            );
          },
        );
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    return Focus(
      focusNode: _keyboardFocusNode,
      autofocus: true,
      onKeyEvent: _handleKeyEvent,
      child: GestureDetector(
        behavior: HitTestBehavior.translucent,
        onTap: () => _keyboardFocusNode.requestFocus(),
        child: Scaffold(
          backgroundColor: _bgBlack,
          body: SafeArea(
            child: LayoutBuilder(
              builder: (context, constraints) {
                final maxW = constraints.maxWidth;
                final maxH = constraints.maxHeight;
                final isWideDesktop = maxW > 520;

                // Constrain the calculator bezel cleanly on wide desktop / web viewports
                // while going full-bleed on phones and compact windows.
                final double shellWidth =
                    isWideDesktop ? math.min(maxW, 430.0) : maxW;
                final double horizontalPad =
                    math.max(12.0, math.min(18.0, shellWidth * 0.042));
                final double gap =
                    math.max(8.0, math.min(14.0, shellWidth * 0.032));

                // Compute button size from both width and height so the 5-row keypad
                // + top bar + display never overflow on any screen aspect ratio.
                final double widthBasedSize =
                    (shellWidth - (horizontalPad * 2) - (gap * 3)) / 4;
                final double maxKeypadHeight = maxH * 0.64;
                final double heightBasedSize =
                    (maxKeypadHeight - (gap * 4)) / 5;
                final double buttonSize = math.max(
                  44.0,
                  math.min(widthBasedSize, heightBasedSize),
                );
                final double keypadWidth = (buttonSize * 4) + (gap * 3);

                return Stack(
                  children: [
                    Center(
                      child: SizedBox(
                        width: keypadWidth + (horizontalPad * 2),
                        height: maxH,
                        child: Padding(
                          padding: EdgeInsets.fromLTRB(
                            horizontalPad,
                            8,
                            horizontalPad,
                            math.max(14.0, gap + 4),
                          ),
                          child: Column(
                            children: [
                              _buildTopBar(),
                              Expanded(
                                child: _buildDisplay(buttonSize),
                              ),
                              SizedBox(height: gap * 1.1),
                              _buildKeypad(buttonSize, gap),
                            ],
                          ),
                        ),
                      ),
                    ),
                    if (_toastMessage != null)
                      Positioned(
                        top: 16,
                        left: 0,
                        right: 0,
                        child: Center(
                          child: Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 16,
                              vertical: 8,
                            ),
                            decoration: BoxDecoration(
                              color: const Color(0xFF2C2C2E),
                              borderRadius: BorderRadius.circular(20),
                            ),
                            child: Text(
                              _toastMessage!,
                              style: const TextStyle(
                                color: Colors.white,
                                fontSize: 13,
                                fontWeight: FontWeight.w500,
                              ),
                            ),
                          ),
                        ),
                      ),
                  ],
                );
              },
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildTopBar() {
    return SizedBox(
      height: 44,
      child: Row(
        children: [
          IconButton(
            key: const Key('history_button'),
            tooltip: 'History',
            onPressed: _openHistorySheet,
            icon: const Icon(
              Icons.list_rounded,
              color: _operatorOrange,
              size: 26,
            ),
          ),
          const Spacer(),
          if (_engine.canBackspace)
            IconButton(
              key: const Key('backspace_button'),
              tooltip: 'Delete last digit',
              onPressed: _engine.backspace,
              icon: const Icon(
                Icons.backspace_outlined,
                color: _secondaryText,
                size: 21,
              ),
            ),
        ],
      ),
    );
  }

  Widget _buildDisplay(double buttonSize) {
    final displayText = _engine.formattedDisplay;
    final double baseFontSize = math.min(92.0, math.max(52.0, buttonSize * 1.02));
    final double trailFontSize = math.max(18.0, buttonSize * 0.28);

    return GestureDetector(
      key: const Key('calculator_display_area'),
      behavior: HitTestBehavior.opaque,
      onHorizontalDragEnd: (details) {
        final velocity = details.primaryVelocity ?? 0;
        if (velocity.abs() > 120) {
          _engine.backspace();
        }
      },
      onLongPress: _copyDisplay,
      child: Container(
        width: double.infinity,
        padding: const EdgeInsets.symmetric(horizontal: 6),
        alignment: Alignment.bottomRight,
        child: Column(
          mainAxisAlignment: MainAxisAlignment.end,
          crossAxisAlignment: CrossAxisAlignment.end,
          children: [
            if (_engine.expressionTrail.isNotEmpty)
              Padding(
                padding: const EdgeInsets.only(bottom: 4),
                child: FittedBox(
                  fit: BoxFit.scaleDown,
                  alignment: Alignment.centerRight,
                  child: Text(
                    _engine.expressionTrail,
                    key: const Key('expression_trail'),
                    maxLines: 1,
                    style: TextStyle(
                      color: _secondaryText,
                      fontSize: trailFontSize,
                      fontWeight: FontWeight.w400,
                      height: 1.15,
                      fontFeatures: const [FontFeature.tabularFigures()],
                    ),
                  ),
                ),
              ),
            FittedBox(
              fit: BoxFit.scaleDown,
              alignment: Alignment.centerRight,
              child: Text(
                displayText,
                key: const Key('calculator_display'),
                maxLines: 1,
                style: TextStyle(
                  color: Colors.white,
                  fontSize: baseFontSize,
                  fontWeight: FontWeight.w300,
                  letterSpacing: -1.5,
                  height: 1.05,
                  fontFeatures: const [FontFeature.tabularFigures()],
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildKeypad(double size, double gap) {
    final activeOp = _engine.activeOperator;

    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        // Row 1: AC/C, +/-, %, ÷
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            _AppleCalcButton(
              buttonKey: const Key('btn_clear'),
              label: _engine.clearLabel,
              size: size,
              backgroundColor: _utilityGray,
              pressedColor: _utilityGrayPressed,
              foregroundColor: Colors.black,
              fontSize: size * 0.39,
              fontWeight: FontWeight.w500,
              forcePressed: _keyboardPressedKey == 'AC',
              onTap: _engine.clear,
              onLongPress: _engine.clearAll,
            ),
            _AppleCalcButton(
              buttonKey: const Key('btn_sign'),
              label: '+/−',
              size: size,
              backgroundColor: _utilityGray,
              pressedColor: _utilityGrayPressed,
              foregroundColor: Colors.black,
              fontSize: size * 0.36,
              fontWeight: FontWeight.w500,
              onTap: _engine.toggleSign,
            ),
            _AppleCalcButton(
              buttonKey: const Key('btn_percent'),
              label: '%',
              size: size,
              backgroundColor: _utilityGray,
              pressedColor: _utilityGrayPressed,
              foregroundColor: Colors.black,
              fontSize: size * 0.40,
              fontWeight: FontWeight.w500,
              forcePressed: _keyboardPressedKey == '%',
              onTap: _engine.applyPercent,
            ),
            _AppleCalcButton(
              buttonKey: const Key('btn_divide'),
              label: '÷',
              size: size,
              backgroundColor: _operatorOrange,
              pressedColor: _operatorOrangePressed,
              foregroundColor: Colors.white,
              isSelected: activeOp == CalcOperator.divide,
              selectedBackgroundColor: Colors.white,
              selectedForegroundColor: _operatorOrange,
              fontSize: size * 0.50,
              fontWeight: FontWeight.w400,
              forcePressed: _keyboardPressedKey == '÷',
              onTap: () => _engine.inputOperator(CalcOperator.divide),
            ),
          ],
        ),
        SizedBox(height: gap),
        // Row 2: 7, 8, 9, ×
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            _digitButton('7', size),
            _digitButton('8', size),
            _digitButton('9', size),
            _AppleCalcButton(
              buttonKey: const Key('btn_multiply'),
              label: '×',
              size: size,
              backgroundColor: _operatorOrange,
              pressedColor: _operatorOrangePressed,
              foregroundColor: Colors.white,
              isSelected: activeOp == CalcOperator.multiply,
              selectedBackgroundColor: Colors.white,
              selectedForegroundColor: _operatorOrange,
              fontSize: size * 0.50,
              fontWeight: FontWeight.w400,
              forcePressed: _keyboardPressedKey == '×',
              onTap: () => _engine.inputOperator(CalcOperator.multiply),
            ),
          ],
        ),
        SizedBox(height: gap),
        // Row 3: 4, 5, 6, −
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            _digitButton('4', size),
            _digitButton('5', size),
            _digitButton('6', size),
            _AppleCalcButton(
              buttonKey: const Key('btn_subtract'),
              label: '−',
              size: size,
              backgroundColor: _operatorOrange,
              pressedColor: _operatorOrangePressed,
              foregroundColor: Colors.white,
              isSelected: activeOp == CalcOperator.subtract,
              selectedBackgroundColor: Colors.white,
              selectedForegroundColor: _operatorOrange,
              fontSize: size * 0.50,
              fontWeight: FontWeight.w400,
              forcePressed: _keyboardPressedKey == '−',
              onTap: () => _engine.inputOperator(CalcOperator.subtract),
            ),
          ],
        ),
        SizedBox(height: gap),
        // Row 4: 1, 2, 3, +
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            _digitButton('1', size),
            _digitButton('2', size),
            _digitButton('3', size),
            _AppleCalcButton(
              buttonKey: const Key('btn_add'),
              label: '+',
              size: size,
              backgroundColor: _operatorOrange,
              pressedColor: _operatorOrangePressed,
              foregroundColor: Colors.white,
              isSelected: activeOp == CalcOperator.add,
              selectedBackgroundColor: Colors.white,
              selectedForegroundColor: _operatorOrange,
              fontSize: size * 0.50,
              fontWeight: FontWeight.w400,
              forcePressed: _keyboardPressedKey == '+',
              onTap: () => _engine.inputOperator(CalcOperator.add),
            ),
          ],
        ),
        SizedBox(height: gap),
        // Row 5: 0 (double-wide pill), ., =
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            _AppleCalcButton(
              buttonKey: const Key('btn_0'),
              label: '0',
              size: size,
              width: (size * 2) + gap,
              alignLeftInFirstColumn: true,
              backgroundColor: _digitGray,
              pressedColor: _digitGrayPressed,
              foregroundColor: Colors.white,
              fontSize: size * 0.44,
              fontWeight: FontWeight.w400,
              forcePressed: _keyboardPressedKey == '0',
              onTap: () => _engine.inputDigit('0'),
            ),
            _AppleCalcButton(
              buttonKey: const Key('btn_decimal'),
              label: '.',
              size: size,
              backgroundColor: _digitGray,
              pressedColor: _digitGrayPressed,
              foregroundColor: Colors.white,
              fontSize: size * 0.48,
              fontWeight: FontWeight.w500,
              forcePressed: _keyboardPressedKey == '.',
              onTap: _engine.inputDecimal,
            ),
            _AppleCalcButton(
              buttonKey: const Key('btn_equals'),
              label: '=',
              size: size,
              backgroundColor: _operatorOrange,
              pressedColor: _operatorOrangePressed,
              foregroundColor: Colors.white,
              fontSize: size * 0.50,
              fontWeight: FontWeight.w400,
              forcePressed: _keyboardPressedKey == '=',
              onTap: _engine.evaluate,
            ),
          ],
        ),
      ],
    );
  }

  Widget _digitButton(String digit, double size) {
    return _AppleCalcButton(
      buttonKey: Key('btn_$digit'),
      label: digit,
      size: size,
      backgroundColor: _digitGray,
      pressedColor: _digitGrayPressed,
      foregroundColor: Colors.white,
      fontSize: size * 0.44,
      fontWeight: FontWeight.w400,
      forcePressed: _keyboardPressedKey == digit,
      onTap: () => _engine.inputDigit(digit),
    );
  }
}

class _AppleCalcButton extends StatefulWidget {
  const _AppleCalcButton({
    required this.buttonKey,
    required this.label,
    required this.size,
    required this.backgroundColor,
    required this.pressedColor,
    required this.foregroundColor,
    required this.fontSize,
    required this.fontWeight,
    required this.onTap,
    this.width,
    this.alignLeftInFirstColumn = false,
    this.isSelected = false,
    this.selectedBackgroundColor,
    this.selectedForegroundColor,
    this.forcePressed = false,
    this.onLongPress,
  });

  final Key buttonKey;
  final String label;
  final double size;
  final double? width;
  final bool alignLeftInFirstColumn;
  final Color backgroundColor;
  final Color pressedColor;
  final Color foregroundColor;
  final bool isSelected;
  final Color? selectedBackgroundColor;
  final Color? selectedForegroundColor;
  final double fontSize;
  final FontWeight fontWeight;
  final bool forcePressed;
  final VoidCallback onTap;
  final VoidCallback? onLongPress;

  @override
  State<_AppleCalcButton> createState() => _AppleCalcButtonState();
}

class _AppleCalcButtonState extends State<_AppleCalcButton> {
  bool _isPressed = false;

  @override
  Widget build(BuildContext context) {
    final activePress = _isPressed || widget.forcePressed;
    final double targetWidth = widget.width ?? widget.size;

    final Color bgColor;
    final Color fgColor;
    if (activePress) {
      bgColor = widget.pressedColor;
      fgColor = widget.foregroundColor;
    } else if (widget.isSelected) {
      bgColor = widget.selectedBackgroundColor ?? Colors.white;
      fgColor = widget.selectedForegroundColor ?? widget.backgroundColor;
    } else {
      bgColor = widget.backgroundColor;
      fgColor = widget.foregroundColor;
    }

    return Semantics(
      button: true,
      label: widget.label,
      child: MouseRegion(
        cursor: SystemMouseCursors.click,
        child: GestureDetector(
          key: widget.buttonKey,
          behavior: HitTestBehavior.opaque,
          onTapDown: (_) => setState(() => _isPressed = true),
          onTapUp: (_) {
            setState(() => _isPressed = false);
            widget.onTap();
          },
          onTapCancel: () => setState(() => _isPressed = false),
          onLongPress: widget.onLongPress == null
              ? null
              : () {
                  setState(() => _isPressed = false);
                  widget.onLongPress!();
                },
          child: AnimatedContainer(
            duration: activePress
                ? const Duration(milliseconds: 35)
                : const Duration(milliseconds: 220),
            curve: Curves.easeOut,
            width: targetWidth,
            height: widget.size,
            decoration: BoxDecoration(
              color: bgColor,
              borderRadius: BorderRadius.circular(widget.size / 2),
            ),
            alignment: widget.alignLeftInFirstColumn
                ? Alignment.centerLeft
                : Alignment.center,
            child: widget.alignLeftInFirstColumn
                ? SizedBox(
                    width: widget.size,
                    height: widget.size,
                    child: Center(
                      child: Text(
                        widget.label,
                        style: TextStyle(
                          color: fgColor,
                          fontSize: widget.fontSize,
                          fontWeight: widget.fontWeight,
                          height: 1.0,
                        ),
                      ),
                    ),
                  )
                : AnimatedDefaultTextStyle(
                    duration: const Duration(milliseconds: 180),
                    style: TextStyle(
                      color: fgColor,
                      fontSize: widget.fontSize,
                      fontWeight: widget.fontWeight,
                      height: 1.0,
                    ),
                    child: Text(widget.label),
                  ),
          ),
        ),
      ),
    );
  }
}
