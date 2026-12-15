/// 房贷计算请求：字段名与接口完全一致（`total` / `month` / `yearPer`）。
class MortgageRequest {
  const MortgageRequest({
    required this.total,
    required this.month,
    required this.yearPer,
  });

  /// 贷款总额（元）。
  final double total;

  /// 贷款期数（月）。
  final int month;

  /// 年利率（百分数，如 3.55 表示 3.55%）。
  final double yearPer;

  Map<String, dynamic> toJson() => <String, dynamic>{
    'total': total,
    'month': month,
    'yearPer': yearPer,
  };
}

/// 房贷计算结果。
///
/// 接口返回纯文本（如 `每月还[3674.66]元`），因此：
/// - [raw] 保留接口原文，用于结果卡切换时的 key；
/// - [monthly] 从方括号或「xx元」中解析出的月供，供大字号高亮；
/// - 解析不到时 [monthly] 为 null，结果卡只展示标题。
class MortgageResult {
  const MortgageResult({required this.raw, this.monthly});

  final String raw;
  final double? monthly;

  factory MortgageResult.parse(String raw) {
    final String text = raw.trim();
    return MortgageResult(raw: text, monthly: _parseMonthly(text));
  }

  /// 优先取方括号内的金额（当前线上格式），否则取第一个「xx元」。
  static double? _parseMonthly(String text) {
    final RegExpMatch? bracket = RegExp(
      r'\[\s*([0-9][0-9,]*(?:\.[0-9]+)?)\s*\]',
    ).firstMatch(text);
    if (bracket != null) {
      return double.tryParse(bracket.group(1)!.replaceAll(',', ''));
    }

    final RegExpMatch? yuan = RegExp(r'([0-9][0-9,]*(?:\.[0-9]+)?)\s*元')
        .firstMatch(text);
    if (yuan != null) {
      return double.tryParse(yuan.group(1)!.replaceAll(',', ''));
    }
    return null;
  }
}

/// 本期本息拆分：利息 = 剩余本金 × 月利率，本金 = 月供 − 利息。
///
/// 先按「分」四舍五入再倒推本金，保证 `本金 + 利息 == 月供`，
/// 与银行账单的拆分口径一致（不会出现 0.01 的凑整差）。
class MortgageBreakdown {
  const MortgageBreakdown({
    required this.principal,
    required this.interest,
    required this.monthly,
  });

  /// 本期本金（元）。
  final double principal;

  /// 本期利息（元）。
  final double interest;

  /// 月供（元），等于 [principal] + [interest]。
  final double monthly;

  /// 参数不成立（月供/本金/利率非正）时返回 null，调用方不渲染拆分。
  static MortgageBreakdown? of({
    required MortgageRequest request,
    required double monthly,
  }) {
    if (monthly <= 0 || request.total <= 0 || request.yearPer <= 0) {
      return null;
    }
    final double interest = _toCents(
      request.total * request.yearPer / 100 / 12,
    );
    final double principal = _toCents(monthly - interest);
    if (principal < 0) return null;
    return MortgageBreakdown(
      principal: principal,
      interest: interest,
      monthly: monthly,
    );
  }

  /// 本金占月供的比例，用于比例条；月供为 0 时返回 0。
  double get principalRatio => monthly <= 0 ? 0 : principal / monthly;

  static double _toCents(double value) => (value * 100).roundToDouble() / 100;
}
