/// 接口 JSON 的宽松解析工具：后端字段类型可能是 int / String / null。
int readerAsInt(Object? value, {int fallback = 0}) {
  if (value is int) return value;
  if (value is num) return value.toInt();
  return int.tryParse(value?.toString() ?? '') ?? fallback;
}

double readerAsDouble(Object? value, {double fallback = 0}) {
  if (value is double) return value;
  if (value is num) return value.toDouble();
  return double.tryParse(value?.toString() ?? '') ?? fallback;
}

String readerAsString(Object? value, {String fallback = ''}) {
  if (value == null) return fallback;
  final String text = value.toString();
  return text.isEmpty ? fallback : text;
}

String? readerAsNullableString(Object? value) {
  if (value == null) return null;
  final String text = value.toString().trim();
  return text.isEmpty ? null : text;
}

bool readerAsBool(Object? value, {bool fallback = false}) {
  if (value is bool) return value;
  if (value is num) return value != 0;
  if (value == null) return fallback;
  final String text = value.toString().toLowerCase();
  if (text == 'true' || text == '1') return true;
  if (text == 'false' || text == '0') return false;
  return fallback;
}

Map<String, dynamic>? readerAsMap(Object? value) {
  if (value is Map<String, dynamic>) return value;
  if (value is Map) {
    return value.map(
      (Object? key, Object? item) => MapEntry<String, dynamic>(key.toString(), item),
    );
  }
  return null;
}

List<Map<String, dynamic>> readerAsMapList(Object? value) {
  if (value is! List) return const <Map<String, dynamic>>[];
  return value
      .map(readerAsMap)
      .whereType<Map<String, dynamic>>()
      .toList(growable: false);
}
