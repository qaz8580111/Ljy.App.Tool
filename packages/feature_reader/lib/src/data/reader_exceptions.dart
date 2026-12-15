/// 阅读业务的异常分类：表现层只依赖这些类型决定 UI 状态。
sealed class ReaderException implements Exception {
  const ReaderException(this.message);

  final String message;

  @override
  String toString() => message;
}

/// 登录态失效（HTTP 401 或业务 code=401）。
class ReaderUnauthorizedException extends ReaderException {
  const ReaderUnauthorizedException() : super('登录已失效，请重新登录');
}

/// 网络不可用、超时。
class ReaderNetworkException extends ReaderException {
  const ReaderNetworkException(super.message);
}

/// 接口返回业务错误。
class ReaderApiException extends ReaderException {
  const ReaderApiException(this.code, String message) : super(message);

  final int code;
}

/// 响应结构无法解析。
class ReaderParseException extends ReaderException {
  const ReaderParseException(super.message);
}
