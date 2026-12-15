import '../data/models/mortgage_models.dart';
import '../data/mortgage_api.dart';

/// 房贷领域仓储：页面只依赖它，不直接接触 HTTP 细节。
class MortgageRepository {
  const MortgageRepository(this._api);

  final MortgageApi _api;

  Future<MortgageResult> calculate(MortgageRequest request) =>
      _api.calculate(request);
}
