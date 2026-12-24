/// 服务端字段类型不完全稳定（数字可能以字符串返回），这里统一做宽松转换。
library;

Map<String, dynamic>? oilAsMap(Object? value) {
  if (value is Map<String, dynamic>) return value;
  if (value is Map) {
    return value.map(
      (Object? key, Object? item) => MapEntry<String, dynamic>('$key', item),
    );
  }
  return null;
}

List<Map<String, dynamic>> oilAsMapList(Object? value) {
  if (value is! List) return const <Map<String, dynamic>>[];
  return <Map<String, dynamic>>[
    for (final Object? item in value)
      if (oilAsMap(item) case final Map<String, dynamic> map) map,
  ];
}

String oilAsString(Object? value) {
  if (value == null) return '';
  if (value is String) return value;
  return '$value';
}

int oilAsInt(Object? value, {int fallback = 0}) {
  if (value is int) return value;
  if (value is num) return value.toInt();
  if (value is String) return int.tryParse(value.trim()) ?? fallback;
  return fallback;
}

double? oilAsNullableDouble(Object? value) {
  if (value == null) return null;
  if (value is double) return value;
  if (value is num) return value.toDouble();
  if (value is String) return double.tryParse(value.trim());
  return null;
}

/// 服务端时间统一为 `yyyy-MM-dd HH:mm:ss`，兼容 ISO8601 的 `T` 分隔写法。
DateTime? oilParseDateTime(Object? value) {
  final String text = oilAsString(value).trim();
  if (text.isEmpty) return null;
  return DateTime.tryParse(text.replaceFirst(' ', 'T'));
}
