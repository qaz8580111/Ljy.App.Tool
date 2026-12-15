/// 房贷业务异常：与记账模块保持同一套分层，表现层只展示 [message]。
sealed class MortgageException implements Exception {
  const MortgageException(this.message);

  /// 可直接展示给用户的中文提示。
  final String message;

  @override
  String toString() => '$runtimeType: $message';
}

/// 网络不可用、DNS / TLS 失败等。
final class MortgageNetworkException extends MortgageException {
  const MortgageNetworkException([super.message = '网络请求失败，请检查网络后重试']);
}

/// 请求超时。
final class MortgageTimeoutException extends MortgageException {
  const MortgageTimeoutException([super.message = '请求超时，请稍后重试']);
}

/// 接口路径不存在，通常意味着 App 与服务端版本不一致。
final class MortgageNotFoundException extends MortgageException {
  const MortgageNotFoundException([super.message = '接口不存在（404），请确认服务端版本']);
}

/// 服务端返回非 2xx。
final class MortgageApiException extends MortgageException {
  const MortgageApiException(this.statusCode, super.message);

  final int statusCode;
}

/// 返回体为空或不是可用的计算结果。
final class MortgageParseException extends MortgageException {
  const MortgageParseException([super.message = '未获取到计算结果，请稍后重试']);
}
