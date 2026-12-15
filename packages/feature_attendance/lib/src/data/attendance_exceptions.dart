/// 考勤业务异常：表现层只依赖这些类型决定提示文案与状态。
sealed class AttendanceException implements Exception {
  const AttendanceException(this.message);

  final String message;

  @override
  String toString() => message;
}

/// 未登录或服务端判定 UserToken 失效。
class AttendanceUnauthorizedException extends AttendanceException {
  const AttendanceUnauthorizedException() : super('用户未登录');
}

/// 网络层失败：超时、DNS、连接被拒绝等。
class AttendanceNetworkException extends AttendanceException {
  const AttendanceNetworkException(super.message);
}

/// 服务端返回 `Code != 200`。
class AttendanceApiException extends AttendanceException {
  const AttendanceApiException(this.code, String message) : super(message);

  final int code;
}

/// 返回结构与约定不一致。
class AttendanceParseException extends AttendanceException {
  const AttendanceParseException(super.message);
}
