/// 业务契约层：跨模块公开的接口、路由与领域事件。
///
/// 任何业务模块都可以依赖本包，但**禁止**依赖其他业务模块包。
library;

export 'src/app_routes.dart';
export 'src/auth/auth_service.dart';

/// Normalizes a configured backend path without changing its case.
String requireApiRoutePrefix(
  String key,
  String value,
  Exception Function(String message) error,
) {
  final String prefix = value.trim().replaceAll(RegExp(r'/+'), '/');
  final String relative = prefix.replaceAll(RegExp(r'^/|/$'), '');
  final Uri? uri = Uri.tryParse(relative);
  if (relative.isEmpty ||
      uri == null ||
      uri.hasScheme ||
      uri.hasAuthority ||
      uri.hasQuery ||
      uri.hasFragment ||
      relative.contains('\\') ||
      uri.pathSegments.any((segment) => segment == '.' || segment == '..')) {
    throw error(
      '请在 config.local.json 中设置有效的 $key（相对路径），并使用 --dart-define-from-file 重新构建',
    );
  }
  return relative;
}
