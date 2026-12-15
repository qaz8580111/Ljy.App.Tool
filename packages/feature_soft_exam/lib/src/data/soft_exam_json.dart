/// 服务端字段类型不完全稳定（数字可能以字符串返回），这里统一做宽松转换。
library;

Map<String, dynamic>? seAsMap(Object? value) {
  if (value is Map<String, dynamic>) return value;
  if (value is Map) {
    return value.map(
      (Object? key, Object? item) => MapEntry<String, dynamic>('$key', item),
    );
  }
  return null;
}

List<Object?> seAsList(Object? value) => value is List ? value : const <Object?>[];

List<Map<String, dynamic>> seAsMapList(Object? value) {
  return <Map<String, dynamic>>[
    for (final Object? item in seAsList(value))
      if (seAsMap(item) case final Map<String, dynamic> map) map,
  ];
}

String seAsString(Object? value) {
  if (value == null) return '';
  if (value is String) return value;
  return '$value';
}

String? seAsNullableString(Object? value) {
  final String text = seAsString(value).trim();
  return text.isEmpty ? null : text;
}

int seAsInt(Object? value, {int fallback = 0}) {
  if (value is int) return value;
  if (value is num) return value.toInt();
  if (value is String) return int.tryParse(value.trim()) ?? fallback;
  return fallback;
}

int? seAsNullableInt(Object? value) {
  if (value == null) return null;
  if (value is int) return value;
  if (value is num) return value.toInt();
  if (value is String) return int.tryParse(value.trim());
  return null;
}

double seAsDouble(Object? value, {double fallback = 0}) {
  if (value is double) return value;
  if (value is num) return value.toDouble();
  if (value is String) return double.tryParse(value.trim()) ?? fallback;
  return fallback;
}

double? seAsNullableDouble(Object? value) {
  if (value == null) return null;
  if (value is double) return value;
  if (value is num) return value.toDouble();
  if (value is String) return double.tryParse(value.trim());
  return null;
}

bool seAsBool(Object? value, {bool fallback = false}) {
  if (value is bool) return value;
  if (value is num) return value != 0;
  if (value is String) {
    final String text = value.trim().toLowerCase();
    if (text == 'true' || text == '1') return true;
    if (text == 'false' || text == '0') return false;
  }
  return fallback;
}

/// 知识点 / 标签统一按中英文逗号、分号、顿号拆分。
List<String> seSplitTags(String? raw) {
  final String text = raw?.trim() ?? '';
  if (text.isEmpty) return const <String>[];
  return <String>[
    for (final String part in text.split(RegExp(r'[,，;；、]')))
      if (part.trim() case final String item when item.isNotEmpty) item,
  ];
}

/// 选项答案归一化为大写字母集合，兼容 `A,C` / `CA` 等表达。
Set<String> seOptionSet(String? raw) {
  final String text = (raw ?? '').toUpperCase();
  return <String>{
    for (final String part in text.split(RegExp(r'[^A-Z]')))
      for (final String letter in part.split(''))
        if (letter.isNotEmpty) letter,
  };
}
