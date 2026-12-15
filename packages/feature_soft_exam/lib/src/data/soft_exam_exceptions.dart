/// 软考模块异常：网络层与业务层共用，页面只读取 [message]。
sealed class SoftExamException implements Exception {
  const SoftExamException(this.message);

  final String message;

  @override
  String toString() => message;
}

class SoftExamApiException extends SoftExamException {
  const SoftExamApiException(this.code, super.message);

  final int code;
}

class SoftExamNetworkException extends SoftExamException {
  const SoftExamNetworkException() : super('网络连接失败，请检查网络后重试');
}

class SoftExamTimeoutException extends SoftExamException {
  const SoftExamTimeoutException() : super('请求超时，请稍后重试');
}

class SoftExamParseException extends SoftExamException {
  const SoftExamParseException() : super('数据解析失败，请稍后重试');
}

class SoftExamUnauthorizedException extends SoftExamException {
  const SoftExamUnauthorizedException() : super('登录状态已失效，请重新登录');
}

class SoftExamNotFoundException extends SoftExamException {
  const SoftExamNotFoundException() : super('请求的内容不存在');
}

class SoftExamNotLoggedInException extends SoftExamException {
  const SoftExamNotLoggedInException() : super('请先登录后再使用软考练习');
}
