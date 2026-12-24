import 'models/oil_models.dart';
import 'oil_api.dart';
import 'oil_api_client.dart';
import 'oil_exceptions.dart';
import 'oil_json.dart';

/// 真实接口实现：只做协议转换，不做业务校验。
class OilApiImpl implements OilApi {
  OilApiImpl({OilApiClient? client}) : _client = client ?? OilApiClient();

  final OilApiClient _client;

  @override
  Future<OilOverview> getOverview() async {
    final Object? data = await _client.getOverview();
    final Map<String, dynamic>? map = oilAsMap(data);
    if (map == null) throw const OilParseException();
    return OilOverview.fromJson(map);
  }
}
