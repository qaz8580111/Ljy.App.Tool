/// 记账业务异常：统一由数据层抛出，表现层只负责把 [message] 展示给用户。
sealed class LedgerException implements Exception {
  const LedgerException(this.message);

  /// 可直接展示给用户的中文提示。
  final String message;

  @override
  String toString() => '$runtimeType: $message';
}

/// 网络不可用、DNS / TLS 失败等。
final class LedgerNetworkException extends LedgerException {
  const LedgerNetworkException([super.message = '网络请求失败，请检查网络后重试']);
}

/// 请求超时。
final class LedgerTimeoutException extends LedgerException {
  const LedgerTimeoutException([super.message = '请求超时，请稍后重试']);
}

/// 接口路径不存在，通常意味着 App 与服务端版本不一致。
final class LedgerNotFoundException extends LedgerException {
  const LedgerNotFoundException([super.message = '接口不存在（404），请确认服务端版本']);
}

/// 登录态失效。
final class LedgerUnauthorizedException extends LedgerException {
  const LedgerUnauthorizedException([super.message = '登录状态已失效，请重新登录']);
}

/// 服务端返回非 2xx 或业务码非成功。
final class LedgerApiException extends LedgerException {
  const LedgerApiException(this.statusCode, super.message);

  final int statusCode;
}

/// 返回体不是预期的 JSON / 结构。
final class LedgerParseException extends LedgerException {
  const LedgerParseException([super.message = '数据解析失败，请稍后重试']);
}
