/// 宽松的 JSON 取值工具：服务端字段命名不统一，且大量字段可能为 null。
library;

Map<String, dynamic>? attendanceAsMap(Object? value) {
  if (value is Map<String, dynamic>) return value;
  if (value is Map) {
    return value.map(
      (Object? key, Object? item) => MapEntry('$key', item),
    );
  }
  return null;
}

List<dynamic> attendanceAsList(Object? value) {
  if (value is List) return value;
  return const <dynamic>[];
}

/// 对象数组：过滤掉非对象项，避免个别脏数据让整页失败。
List<Map<String, dynamic>> attendanceAsMapList(Object? value) {
  return <Map<String, dynamic>>[
    for (final Object? item in attendanceAsList(value))
      if (attendanceAsMap(item) case final Map<String, dynamic> map) map,
  ];
}

String attendanceAsString(Object? value, {String fallback = ''}) {
  if (value == null) return fallback;
  final String text = '$value'.trim();
  return text.isEmpty ? fallback : text;
}

/// 仅用于需要区分「空」与「有值」的字段。
String? attendanceAsNullableString(Object? value) {
  final String text = attendanceAsString(value);
  return text.isEmpty ? null : text;
}

int attendanceAsInt(Object? value, {int fallback = 0}) {
  if (value is int) return value;
  if (value is num) return value.toInt();
  if (value is String) return int.tryParse(value.trim()) ?? fallback;
  return fallback;
}
