/// JSON 读取工具：记账接口的金额 / 数量可能是数字也可能是字符串，
/// 这里统一宽松转换，避免单条脏数据导致整页解析失败。
library;

Map<String, dynamic>? ledgerAsMap(Object? value) {
  if (value is Map<String, dynamic>) return value;
  if (value is Map) {
    return value.map(
      (Object? key, Object? item) => MapEntry<String, dynamic>('$key', item),
    );
  }
  return null;
}

List<Object?> ledgerAsList(Object? value) =>
    value is List ? value : const <Object?>[];

List<Map<String, dynamic>> ledgerAsMapList(Object? value) {
  return <Map<String, dynamic>>[
    for (final Object? item in ledgerAsList(value))
      if (ledgerAsMap(item) case final Map<String, dynamic> map) map,
  ];
}

String ledgerAsString(Object? value) {
  if (value == null) return '';
  if (value is String) return value;
  return '$value';
}

String? ledgerAsNullableString(Object? value) {
  final String text = ledgerAsString(value).trim();
  return text.isEmpty ? null : text;
}

int ledgerAsInt(Object? value, {int fallback = 0}) {
  if (value is int) return value;
  if (value is num) return value.toInt();
  if (value is String) return int.tryParse(value.trim()) ?? fallback;
  return fallback;
}

double ledgerAsDouble(Object? value, {double fallback = 0}) {
  if (value is num) return value.toDouble();
  if (value is String) return double.tryParse(value.trim()) ?? fallback;
  return fallback;
}
