import 'package:flutter/widgets.dart';

/// 路由上下文：模块页面不接触 GoRouter，只接收宿主解析好的参数。
@immutable
class ModuleRouteContext {
  const ModuleRouteContext({
    required this.uri,
    this.pathParameters = const <String, String>{},
  });

  final Uri uri;

  final Map<String, String> pathParameters;

  String? operator [](String name) => pathParameters[name];

  String requireParam(String name) {
    final value = pathParameters[name];
    if (value == null || value.isEmpty) {
      throw StateError('路由缺少必要参数: $name');
    }
    return value;
  }
}

typedef ModulePageBuilder = Widget Function(
  BuildContext context,
  ModuleRouteContext routeContext,
);

/// 模块内部子路由声明，[path] 为相对于模块前缀的相对路径。
@immutable
class ModuleRoute {
  const ModuleRoute({
    required this.path,
    required this.builder,
    this.name,
  });

  /// 例如 `/book/:bookId`；宿主会拼成 `/reader/book/:bookId`。
  final String path;

  final String? name;

  final ModulePageBuilder builder;

  String get relativePath => path.startsWith('/') ? path.substring(1) : path;

  String routeName(String moduleId) {
    final suffix = name ??
        relativePath.replaceAll(RegExp(r'[^A-Za-z0-9]+'), '_').replaceAll(RegExp(r'^_|_$'), '');
    return '$moduleId.$suffix';
  }
}
