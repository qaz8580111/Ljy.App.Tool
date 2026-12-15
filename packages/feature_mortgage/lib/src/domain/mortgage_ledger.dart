import 'dart:math' as math;

/// 房贷台账：从锚点余额出发，按「每月 22 日 00:00 结转」推出任意时刻的默认输入。
///
/// 数据来源（真实贷款）：
/// - 当前余额 480384.80 元（2026-12-08 时点，即 2026-12-22 这期还款前）
/// - 贷款到期日 2048-11-22，剩余 264 期
/// - 执行年利率 3.2%，等额本息，月供 2537.02 元
/// - 本期本息拆分：本金 1255.99 / 利息 1281.03
///
/// 建模方式：锚点为「2026-12-22 00:00 结转前」的状态，之后每跨一个月 22 日 00:00
/// 就结清一期（利息 = 余额 × 月利率，本金 = 月供 − 利息），余额按「分」整数递减，
/// 避免浮点累积误差。月供在这条台账里恒定（固定利率等额本息）。
abstract final class MortgageLedger {
  /// 执行年利率（%）。文本与计算共用同一来源。
  static const double annualRate = 3.2;

  /// 锚点：2026-12-22 00:00 结转前的余额（单位：分）。
  static const int _anchorBalanceCents = 48038480;

  /// 锚点时的剩余期数。
  static const int _anchorRemaining = 264;

  /// 等额本息月供（单位：分）。
  static const int _monthlyPaymentCents = 253702;

  /// 首个结转节点：每月 22 日 00:00。
  static const int _nodeDay = 22;

  static final DateTime _anchorNode = DateTime(2026, 12, _nodeDay);

  static const double _monthlyRate = annualRate / 100 / 12;

  /// 年利率文本：`3.2`（去掉无意义的尾零，供输入框回显）。
  static final String _rateText = annualRate
      .toStringAsFixed(2)
      .replaceFirst(RegExp(r'0+$'), '')
      .replaceFirst(RegExp(r'\.$'), '');

  /// 计算 [now] 时刻的默认输入值（金额 / 期数 / 年利率）。
  static MortgageLedgerInput resolve({DateTime? now}) {
    final DateTime current = now ?? DateTime.now();
    final int elapsed = elapsedPayments(current);

    int balanceCents = _anchorBalanceCents;
    for (int i = 0; i < elapsed; i++) {
      final int interestCents = (balanceCents * _monthlyRate).round();
      balanceCents -= _monthlyPaymentCents - interestCents;
    }

    return MortgageLedgerInput(
      total: (balanceCents / 100).toStringAsFixed(2),
      month: '${math.max(0, _anchorRemaining - elapsed)}',
      yearPer: _rateText,
    );
  }

  /// 截至 [now] 已结转的期数：锚点前为 0，此后每遇到一个 22 日 00:00 加一。
  static int elapsedPayments(DateTime now) {
    if (now.isBefore(_anchorNode)) return 0;
    final int months =
        (now.year - _anchorNode.year) * 12 + (now.month - _anchorNode.month);
    final int elapsed = now.day >= _nodeDay ? months + 1 : months;
    return elapsed.clamp(0, _anchorRemaining);
  }
}

/// 台账推导出的默认输入值（可直接写入输入框的字符串）。
class MortgageLedgerInput {
  const MortgageLedgerInput({
    required this.total,
    required this.month,
    required this.yearPer,
  });

  /// 当前剩余本金，如 `480384.80`。
  final String total;

  /// 剩余期数，如 `264`。
  final String month;

  /// 执行年利率，如 `3.2`。
  final String yearPer;
}
