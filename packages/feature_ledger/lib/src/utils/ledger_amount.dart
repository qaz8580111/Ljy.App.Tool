/// 金额输入规则：严格对齐原小程序的键盘语义，并修正「+ / -」无效键的问题。
library;

/// 初始金额。
const String ledgerAmountZero = '0.00';

/// 金额展示：统一两位小数。
String ledgerMoney(double value) => value.toStringAsFixed(2);

/// 按下一个字符（数字或小数点），返回新的金额字符串。
String ledgerAmountOnKey(String current, String key) {
  if (!RegExp(r'^[0-9.]$').hasMatch(key)) return current;

  String next;
  if (current == ledgerAmountZero || current == '0') {
    next = key == '.' ? '0.' : key;
  } else {
    next = '$current$key';
  }

  // 多个小数点只保留第一个。
  final int firstDot = next.indexOf('.');
  if (firstDot >= 0) {
    next =
        next.substring(0, firstDot + 1) +
        next.substring(firstDot + 1).replaceAll('.', '');
    // 小数位超过两位直接截断。
    if (next.length - firstDot - 1 > 2) {
      next = next.substring(0, firstDot + 3);
    }
  }
  return next.isEmpty ? ledgerAmountZero : next;
}

/// 退格：长度不足时回落为 `0.00`，避免出现空串。
String ledgerAmountOnBackspace(String current) {
  if (current.length > 1) return current.substring(0, current.length - 1);
  return ledgerAmountZero;
}

/// 提交用金额：解析失败按 0 处理。
double ledgerParseAmount(String text) {
  final String normalized = text.trim();
  if (normalized.isEmpty) return 0;
  return double.tryParse(normalized) ?? 0;
}
