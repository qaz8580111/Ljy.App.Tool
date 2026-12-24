/// 油价业务异常：表现层只展示 [message]。
sealed class OilException implements Exception {
  const OilException(this.message);

  /// 可直接展示给用户的中文提示。
  final String message;

  @override
  String toString() => '$runtimeType: $message';
}

/// 网络不可用、DNS / TLS 失败或配置缺失。
final class OilNetworkException extends OilException {
  const OilNetworkException([super.message = '网络请求失败，请检查网络后重试']);
}

/// 请求超时。
final class OilTimeoutException extends OilException {
  const OilTimeoutException([super.message = '请求超时，请稍后重试']);
}

/// 接口路径不存在，通常意味着 App 与服务端版本不一致。
final class OilNotFoundException extends OilException {
  const OilNotFoundException([super.message = '接口不存在（404），请确认服务端版本']);
}

/// 服务端返回非成功业务码。
final class OilApiException extends OilException {
  const OilApiException(this.code, super.message);

  final int code;
}

/// 返回体为空或字段结构不符合预期。
final class OilParseException extends OilException {
  const OilParseException([super.message = '油价数据解析失败，请稍后重试']);
}
