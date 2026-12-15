import 'package:app_core/app_core.dart';
import 'package:app_ui/app_ui.dart';
import 'package:business_api/business_api.dart';
import 'package:material_ui/material_ui.dart';

import 'package:flutter/foundation.dart';

/// 登录页：本地模拟登录，填入 UserToken 即视为登录成功。
///
/// 阅读等业务通过 [AuthService] 读取 userId 作为接口 UserToken。
class LoginPage extends StatefulWidget {
  const LoginPage({super.key});

  @override
  State<LoginPage> createState() => _LoginPageState();
}

class _LoginPageState extends State<LoginPage> {
  final TextEditingController _input = TextEditingController();
  bool _submitting = false;
  String? _error;

  AuthService get _auth => ServiceLocator.instance.locate<AuthService>();

  @override
  void initState() {
    super.initState();
    const String debugToken = kDebugMode
        ? String.fromEnvironment('DEBUG_USER_TOKEN')
        : '';
    _input.text = _auth.userId ?? debugToken;
  }

  @override
  void dispose() {
    _input.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    final String value = _input.text.trim();
    if (!RegExp(r'^[0-9a-zA-Z_-]{6,64}$').hasMatch(value)) {
      setState(() => _error = '请输入有效的用户 Token');
      return;
    }
    setState(() {
      _submitting = true;
      _error = null;
    });
    try {
      await _auth.signIn(value);
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _submitting = false;
        _error = e.toString();
      });
      return;
    }
    if (!mounted) return;
    setState(() => _submitting = false);
    _leave();
  }

  Future<void> _signOut() async {
    await _auth.signOut();
    if (!mounted) return;
    setState(() => _input.clear());
  }

  void _leave() {
    final RouteService routes = ServiceLocator.instance.locate<RouteService>();
    if (Navigator.of(context).canPop()) {
      Navigator.of(context).pop();
    } else {
      routes.go(AppRoutes.workspace);
    }
  }

  @override
  Widget build(BuildContext context) {
    final String? current = _auth.userId;

    return AppPage(
      title: '登录',
      child: ListView(
        padding: const EdgeInsets.fromLTRB(16, 20, 16, 32),
        children: <Widget>[
          const Text(
            '满灵',
            style: TextStyle(
              fontSize: 24,
              fontWeight: FontWeight.w700,
              color: Color(0xFF111114),
            ),
          ),
          const SizedBox(height: 6),
          const Text(
            '本地模拟登录：填入用户 Token 即可开始使用阅读业务。',
            style: TextStyle(fontSize: 13, height: 1.5, color: Color(0xFF8A8A91)),
          ),
          const SizedBox(height: 20),
          AppCard(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[
                const Text(
                  '用户 Token',
                  style: TextStyle(
                    fontSize: 13,
                    fontWeight: FontWeight.w600,
                    color: Color(0xFF3A3A40),
                  ),
                ),
                const SizedBox(height: 8),
                TextField(
                  controller: _input,
                  enabled: !_submitting,
                  textInputAction: TextInputAction.done,
                  onSubmitted: (_) => _submit(),
                  decoration: InputDecoration(
                    hintText: '请输入 UserToken',
                    errorText: _error,
                    isDense: true,
                    border: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(12),
                    ),
                  ),
                ),
                const SizedBox(height: 16),
                SizedBox(
                  width: double.infinity,
                  child: FilledButton(
                    onPressed: _submitting ? null : _submit,
                    child: Text(_submitting ? '登录中…' : '登录'),
                  ),
                ),
                if (current != null) ...<Widget>[
                  const SizedBox(height: 8),
                  SizedBox(
                    width: double.infinity,
                    child: TextButton(
                      onPressed: _signOut,
                      child: const Text('退出当前账号'),
                    ),
                  ),
                ],
              ],
            ),
          ),
          const SizedBox(height: 14),
          const Text(
            '说明：该 Token 会作为书架/阅读接口的 UserToken 使用，'
            '接入真实登录后由宿主统一替换。',
            style: TextStyle(fontSize: 12, height: 1.6, color: Color(0xFFB0B0B8)),
          ),
        ],
      ),
    );
  }
}
