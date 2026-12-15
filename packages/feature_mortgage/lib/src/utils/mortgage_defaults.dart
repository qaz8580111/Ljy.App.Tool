/// 房贷输入上限（集中管理，避免散落）。
///
/// 默认值不在这里：输入框的预填由 `MortgageLedger` 按当前日期实时推导，
/// 见 `domain/mortgage_ledger.dart`。
abstract final class MortgageDefaults {
  /// 贷款金额上限：1 亿元。
  static const double maxTotal = 100000000;

  /// 还款月数上限：600 期（50 年）。
  static const int maxMonth = 600;

  /// 年利率上限：24%（司法保护上限参考）。
  static const double maxYearPer = 24;
}
