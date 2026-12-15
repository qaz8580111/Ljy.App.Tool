import 'models/mortgage_models.dart';

/// 房贷计算契约：实现可替换（真实接口 / 本地估算 / 测试桩）。
abstract interface class MortgageApi {
  /// 等额本息月供测算。
  Future<MortgageResult> calculate(MortgageRequest request);
}
