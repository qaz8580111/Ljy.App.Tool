import 'package:flutter/services.dart';

/// 金额输入：仅数字与一个小数点，最多两位小数。
class MortgageDecimalFormatter extends TextInputFormatter {
  const MortgageDecimalFormatter();

  @override
  TextEditingValue formatEditUpdate(
    TextEditingValue oldValue,
    TextEditingValue newValue,
  ) {
    final String text = newValue.text;
    if (text.isEmpty) return newValue;
    if (!RegExp(r'^\d*\.?\d{0,2}$').hasMatch(text)) return oldValue;
    if (text == '.') return oldValue;
    return newValue;
  }
}

/// 期数输入：纯数字，最多 [maxLength] 位（默认 9999 期）。
class MortgageIntFormatter extends TextInputFormatter {
  const MortgageIntFormatter({this.maxLength = 4});

  final int maxLength;

  @override
  TextEditingValue formatEditUpdate(
    TextEditingValue oldValue,
    TextEditingValue newValue,
  ) {
    final String text = newValue.text;
    if (text.isEmpty) return newValue;
    if (!RegExp('^\\d{1,$maxLength}\$').hasMatch(text)) return oldValue;
    return newValue;
  }
}
