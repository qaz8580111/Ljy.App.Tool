import 'models/mortgage_models.dart';
import 'mortgage_api.dart';
import 'mortgage_api_client.dart';

/// 真实接口实现：只做协议转换，不做业务校验。
class MortgageApiImpl implements MortgageApi {
  MortgageApiImpl({MortgageApiClient? client})
    : _client = client ?? MortgageApiClient();

  final MortgageApiClient _client;

  @override
  Future<MortgageResult> calculate(MortgageRequest request) async {
    final String raw = await _client.postPlain(
      _client.calculatePath,
      body: request.toJson(),
    );
    return MortgageResult.parse(raw);
  }
}
