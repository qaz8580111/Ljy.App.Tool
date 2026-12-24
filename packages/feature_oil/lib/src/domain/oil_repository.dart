import '../data/models/oil_models.dart';
import '../data/oil_api.dart';

/// 油价领域仓储：页面只依赖它，不直接接触 HTTP 细节。
class OilRepository {
  const OilRepository(this._api);

  final OilApi _api;

  Future<OilOverview> getOverview() => _api.getOverview();
}
