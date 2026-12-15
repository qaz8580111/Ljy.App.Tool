import 'dart:convert';

import 'package:shared_preferences/shared_preferences.dart';

import 'models/soft_exam_models.dart';

/// 模拟考试进度本地存储：交卷后立即清除，避免脏批次。
class SoftExamSessionStore {
  const SoftExamSessionStore();

  static const String _key = 'soft_exam.mock_session.v1';

  Future<SeMockExamSession?> read(String userId) async {
    if (userId.isEmpty) return null;
    final SharedPreferences prefs = await SharedPreferences.getInstance();
    final String? raw = prefs.getString(_key);
    if (raw == null || raw.isEmpty) return null;
    try {
      final Object? decoded = jsonDecode(raw);
      if (decoded is! Map) return null;
      final SeMockExamSession session = SeMockExamSession.fromJson(
        decoded.map(
          (Object? key, Object? value) =>
              MapEntry<String, dynamic>('$key', value),
        ),
      );
      if (session.userId != userId || session.batchNo.isEmpty) return null;
      return session;
    } on Object {
      return null;
    }
  }

  Future<void> save(SeMockExamSession session) async {
    final SharedPreferences prefs = await SharedPreferences.getInstance();
    await prefs.setString(_key, jsonEncode(session.toJson()));
  }

  Future<void> clear() async {
    final SharedPreferences prefs = await SharedPreferences.getInstance();
    await prefs.remove(_key);
  }
}

/// 已选考试科目本地存储：再次进入软考时直接沿用上次科目。
///
/// 只存编码与名称两个字符串，不缓存整个科目对象，避免与服务端题库数据不一致。
class SoftExamSubjectStore {
  const SoftExamSubjectStore();

  static const String _codeKey = 'soft_exam.subject.code.v1';
  static const String _nameKey = 'soft_exam.subject.name.v1';

  /// 读取上次选择的科目编码与名称；未选择过时返回 null。
  Future<({String code, String name})?> read() async {
    final SharedPreferences prefs = await SharedPreferences.getInstance();
    final String code = prefs.getString(_codeKey) ?? '';
    if (code.isEmpty) return null;
    return (code: code, name: prefs.getString(_nameKey) ?? '');
  }

  Future<void> save({required String code, required String name}) async {
    final SharedPreferences prefs = await SharedPreferences.getInstance();
    await prefs.setString(_codeKey, code);
    await prefs.setString(_nameKey, name);
  }

  Future<void> clear() async {
    final SharedPreferences prefs = await SharedPreferences.getInstance();
    await prefs.remove(_codeKey);
    await prefs.remove(_nameKey);
  }
}
