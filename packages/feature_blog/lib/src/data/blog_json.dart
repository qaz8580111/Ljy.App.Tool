/// JSON 读取工具：服务端字段类型并不完全稳定（数字可能以字符串返回），
/// 这里统一做宽松转换，避免单条脏数据导致整页解析失败。
library;

Map<String, dynamic>? blogAsMap(Object? value) {
  if (value is Map<String, dynamic>) return value;
  if (value is Map) {
    return value.map((Object? key, Object? item) => MapEntry<String, dynamic>('$key', item));
  }
  return null;
}

List<Object?> blogAsList(Object? value) => value is List ? value : const <Object?>[];

List<Map<String, dynamic>> blogAsMapList(Object? value) {
  return <Map<String, dynamic>>[
    for (final Object? item in blogAsList(value))
      if (blogAsMap(item) case final Map<String, dynamic> map) map,
  ];
}

String blogAsString(Object? value) {
  if (value == null) return '';
  if (value is String) return value;
  return '$value';
}

String? blogAsNullableString(Object? value) {
  final String text = blogAsString(value).trim();
  return text.isEmpty ? null : text;
}

int blogAsInt(Object? value, {int fallback = 0}) {
  if (value is int) return value;
  if (value is num) return value.toInt();
  if (value is String) return int.tryParse(value.trim()) ?? fallback;
  return fallback;
}

bool blogAsBool(Object? value, {bool fallback = false}) {
  if (value is bool) return value;
  if (value is num) return value != 0;
  if (value is String) {
    final String text = value.trim().toLowerCase();
    if (text == 'true' || text == '1') return true;
    if (text == 'false' || text == '0') return false;
  }
  return fallback;
}

/// 兼容 `[1,2]` 与 `"1,2"` 两种标签 ID 表达。
List<int> blogAsIntList(Object? value) {
  if (value is List) {
    return <int>[
      for (final Object? item in value)
        if (blogAsInt(item) case final int id when id > 0) id,
    ];
  }
  final String text = blogAsString(value);
  if (text.trim().isEmpty) return const <int>[];
  return <int>[
    for (final String part in text.split(','))
      if (int.tryParse(part.trim()) case final int id when id > 0) id,
  ];
}
