/// 时间展示：服务端为 `yyyy-MM-dd HH:mm:ss` 或 ISO `T` 分隔，统一裁到分钟。
library;

String blogFormatDateTime(String raw) {
  final String text = raw.trim();
  if (text.isEmpty) return '';
  final String normalized = text.replaceFirst('T', ' ');
  if (normalized.length <= 16) return normalized;
  return normalized.substring(0, 16);
}

String blogFormatDate(String raw) {
  final String text = raw.trim();
  if (text.isEmpty) return '';
  final String normalized = text.replaceFirst('T', ' ');
  if (normalized.length <= 10) return normalized;
  return normalized.substring(0, 10);
}
