import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import '../../../../../core/theme/app_colors.dart';
import '../../../../../core/utils/currency_formatter.dart';
import '../../../../../core/utils/smooth_modal.dart';
import '../../../../transaction/presentation/widgets/add_transaction_bottom_sheet.dart';

class CalculatorScreen extends StatefulWidget {
  const CalculatorScreen({super.key});

  @override
  State<CalculatorScreen> createState() => _CalculatorScreenState();
}

class _CalculatorScreenState extends State<CalculatorScreen> {
  String _expression = '';
  String _currentInput = '0';
  double? _firstOperand;
  String? _operator;

  void _onDigit(String digit) {
    HapticFeedback.lightImpact();
    setState(() {
      if (_currentInput == '0' && digit != '000') {
        _currentInput = digit;
      } else if (_currentInput != '0') {
        if (_currentInput.length < 12) {
          _currentInput += digit;
        }
      }
    });
  }

  void _onOperator(String op) {
    HapticFeedback.mediumImpact();
    final currentVal = double.tryParse(_currentInput) ?? 0.0;
    setState(() {
      if (_firstOperand == null) {
        _firstOperand = currentVal;
      } else if (_operator != null) {
        _firstOperand = _calculate(_firstOperand!, currentVal, _operator!);
      }
      _operator = op;
      _expression = '${CurrencyFormatter.format(_firstOperand!)} $op';
      _currentInput = '0';
    });
  }

  double _calculate(double a, double b, String op) {
    switch (op) {
      case '+':
        return a + b;
      case '-':
        return a - b;
      case '×':
        return a * b;
      case '÷':
        return b != 0 ? a / b : 0;
      default:
        return b;
    }
  }

  void _onEquals() {
    HapticFeedback.heavyImpact();
    if (_firstOperand != null && _operator != null) {
      final currentVal = double.tryParse(_currentInput) ?? 0.0;
      final result = _calculate(_firstOperand!, currentVal, _operator!);
      setState(() {
        _expression = '${CurrencyFormatter.format(_firstOperand!)} $_operator ${CurrencyFormatter.format(currentVal)} =';
        _currentInput = result.toStringAsFixed(result.truncateToDouble() == result ? 0 : 2);
        _firstOperand = null;
        _operator = null;
      });
    }
  }

  void _onClear() {
    HapticFeedback.lightImpact();
    setState(() {
      _expression = '';
      _currentInput = '0';
      _firstOperand = null;
      _operator = null;
    });
  }

  void _onBackspace() {
    HapticFeedback.lightImpact();
    setState(() {
      if (_currentInput.length > 1) {
        _currentInput = _currentInput.substring(0, _currentInput.length - 1);
      } else {
        _currentInput = '0';
      }
    });
  }

  Widget _buildButton(
    String label, {
    VoidCallback? onTap,
    Color? bgColor,
    Color? textColor,
    Widget? icon,
    int flex = 1,
  }) {
    return Expanded(
      flex: flex,
      child: Padding(
        padding: const EdgeInsets.all(5),
        child: Material(
          color: bgColor ?? Colors.white,
          borderRadius: BorderRadius.circular(18),
          child: InkWell(
            onTap: onTap,
            borderRadius: BorderRadius.circular(18),
            child: Container(
              height: 62,
              alignment: Alignment.center,
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(18),
                border: Border.all(color: AppColors.border.withValues(alpha: 0.5)),
                boxShadow: [
                  BoxShadow(
                    color: Colors.black.withValues(alpha: 0.02),
                    blurRadius: 4,
                    offset: const Offset(0, 2),
                  ),
                ],
              ),
              child: icon ??
                  Text(
                    label,
                    style: TextStyle(
                      fontSize: 22,
                      fontWeight: FontWeight.bold,
                      color: textColor ?? AppColors.textPrimary,
                    ),
                  ),
            ),
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final double displayNum = double.tryParse(_currentInput) ?? 0.0;

    return Scaffold(
      backgroundColor: AppColors.background,
      appBar: AppBar(
        backgroundColor: Colors.transparent,
        elevation: 0,
        title: const Text(
          'Kalkulator Finansial',
          style: TextStyle(
            color: AppColors.textPrimary,
            fontWeight: FontWeight.bold,
            fontSize: 20,
          ),
        ),
        leading: IconButton(
          icon: const Icon(Icons.arrow_back_ios_new_rounded, color: AppColors.textPrimary),
          onPressed: () => Navigator.of(context).pop(),
        ),
      ),
      body: SafeArea(
        child: Column(
          children: [
            // Display Screen
            Expanded(
              child: Container(
                width: double.infinity,
                padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 20),
                alignment: Alignment.bottomRight,
                child: Column(
                  mainAxisAlignment: MainAxisAlignment.end,
                  crossAxisAlignment: CrossAxisAlignment.end,
                  children: [
                    if (_expression.isNotEmpty)
                      Text(
                        _expression,
                        style: const TextStyle(
                          fontSize: 16,
                          fontWeight: FontWeight.w600,
                          color: AppColors.textSecondary,
                        ),
                      ),
                    const SizedBox(height: 8),
                    FittedBox(
                      fit: BoxFit.scaleDown,
                      alignment: Alignment.centerRight,
                      child: Text(
                        CurrencyFormatter.format(displayNum),
                        style: const TextStyle(
                          fontSize: 42,
                          fontWeight: FontWeight.w800,
                          letterSpacing: -1,
                          color: AppColors.textPrimary,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),

            // Catat Button Quick Action
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 8),
              child: SizedBox(
                width: double.infinity,
                height: 48,
                child: ElevatedButton.icon(
                  onPressed: displayNum > 0
                      ? () {
                          Navigator.of(context).pop();
                          SmoothModal.showSmoothBottomSheet(
                            context: context,
                            isScrollControlled: true,
                            backgroundColor: Colors.transparent,
                            shape: const RoundedRectangleBorder(
                              borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
                            ),
                            builder: (_) => const AddTransactionBottomSheet(),
                          );
                        }
                      : null,
                  style: ElevatedButton.styleFrom(
                    backgroundColor: AppColors.primaryLight,
                    foregroundColor: AppColors.primaryDark,
                    elevation: 0,
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(16),
                    ),
                  ),
                  icon: const Icon(Icons.receipt_long_rounded, size: 20),
                  label: const Text(
                    'Catat Jumlah Ini ke Transaksi',
                    style: TextStyle(fontWeight: FontWeight.bold, fontSize: 14),
                  ),
                ),
              ),
            ),

            // In-App Keypad
            Container(
              padding: const EdgeInsets.all(16),
              decoration: const BoxDecoration(
                color: Colors.white,
                borderRadius: BorderRadius.vertical(top: Radius.circular(32)),
                boxShadow: [
                  BoxShadow(
                    color: Colors.black12,
                    blurRadius: 16,
                    offset: Offset(0, -2),
                  ),
                ],
              ),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  // Row 1: C, Backspace, %, ÷
                  Row(
                    children: [
                      _buildButton('C', onTap: _onClear, textColor: AppColors.danger),
                      _buildButton(
                        'del',
                        onTap: _onBackspace,
                        icon: const Icon(Icons.backspace_outlined, color: AppColors.textSecondary),
                      ),
                      _buildButton('%', onTap: () {
                        HapticFeedback.lightImpact();
                        final val = (double.tryParse(_currentInput) ?? 0) / 100;
                        setState(() => _currentInput = val.toString());
                      }, textColor: AppColors.primary),
                      _buildButton('÷', onTap: () => _onOperator('÷'), bgColor: AppColors.primaryLight, textColor: AppColors.primaryDark),
                    ],
                  ),
                  // Row 2: 7, 8, 9, ×
                  Row(
                    children: [
                      _buildButton('7', onTap: () => _onDigit('7')),
                      _buildButton('8', onTap: () => _onDigit('8')),
                      _buildButton('9', onTap: () => _onDigit('9')),
                      _buildButton('×', onTap: () => _onOperator('×'), bgColor: AppColors.primaryLight, textColor: AppColors.primaryDark),
                    ],
                  ),
                  // Row 3: 4, 5, 6, -
                  Row(
                    children: [
                      _buildButton('4', onTap: () => _onDigit('4')),
                      _buildButton('5', onTap: () => _onDigit('5')),
                      _buildButton('6', onTap: () => _onDigit('6')),
                      _buildButton('-', onTap: () => _onOperator('-'), bgColor: AppColors.primaryLight, textColor: AppColors.primaryDark),
                    ],
                  ),
                  // Row 4: 1, 2, 3, +
                  Row(
                    children: [
                      _buildButton('1', onTap: () => _onDigit('1')),
                      _buildButton('2', onTap: () => _onDigit('2')),
                      _buildButton('3', onTap: () => _onDigit('3')),
                      _buildButton('+', onTap: () => _onOperator('+'), bgColor: AppColors.primaryLight, textColor: AppColors.primaryDark),
                    ],
                  ),
                  // Row 5: 000, 0, =
                  Row(
                    children: [
                      _buildButton('000', onTap: () => _onDigit('000'), textColor: AppColors.primaryDark),
                      _buildButton('0', onTap: () => _onDigit('0')),
                      _buildButton(
                        '=',
                        onTap: _onEquals,
                        flex: 2,
                        bgColor: AppColors.primary,
                        textColor: Colors.white,
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}
