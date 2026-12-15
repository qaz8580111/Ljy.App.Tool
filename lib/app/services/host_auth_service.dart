import 'dart:async';
import 'dart:convert';

import 'package:business_api/business_api.dart';
import 'package:crypto/crypto.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// 本地模拟登录：输入 userId 即视为登录，并持久化到本地。
///
/// 接入真实账号体系时，只需替换宿主对 [AuthService] 的注册实现。
class HostAuthService implements AuthService {
  HostAuthService._(this._prefs, this._userId);

  static const String _userIdKey = 'auth.manual_user_id';
  static const String _legacyUserIdKey = 'auth.user_id';

  // 仅用于识别旧版本自动写入的值，不保留凭据本身。
  static const String _legacyDefaultDigest =
      'a0cd0d4111a2cfea41c1e006bd575128d84951887f62eb248a43a5c28ba5b23c';

  static Future<HostAuthService> create() async {
    final SharedPreferences prefs = await SharedPreferences.getInstance();
    final String? saved = prefs.getString(_userIdKey)?.trim();
    final String? legacy = prefs.getString(_legacyUserIdKey)?.trim();
    if (legacy != null) {
      final bool wasDefault =
          sha256.convert(utf8.encode(legacy)).toString() == _legacyDefaultDigest;
      if (saved == null && legacy.isNotEmpty && !wasDefault) {
        await prefs.setString(_userIdKey, legacy);
      }
      await prefs.remove(_legacyUserIdKey);
    }
    final String? current = prefs.getString(_userIdKey)?.trim();
    return HostAuthService._(prefs, current == '' ? null : current);
  }

  final SharedPreferences _prefs;
  final StreamController<String?> _changes =
      StreamController<String?>.broadcast();

  String? _userId;

  @override
  String? get userId => _userId;

  @override
  bool get isLoggedIn => _userId != null;

  @override
  Stream<String?> get changes => _changes.stream;

  @override
  Future<void> signIn(String userId) async {
    final String trimmed = userId.trim();
    if (trimmed.isEmpty) {
      throw ArgumentError('userId 不能为空');
    }
    await _prefs.setString(_userIdKey, trimmed);
    _userId = trimmed;
    _changes.add(trimmed);
  }

  @override
  Future<void> signOut() async {
    await _prefs.remove(_userIdKey);
    _userId = null;
    _changes.add(null);
  }
}
