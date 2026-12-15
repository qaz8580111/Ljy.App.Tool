import 'package:app_core/app_core.dart';
import 'package:business_api/business_api.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/widgets.dart';
import 'package:go_router/go_router.dart';

import '../pages/login_page.dart';
import '../pages/not_found_page.dart';
import '../pages/workspace_page.dart';
import 'adaptive_page.dart';
import 'module_gate.dart';

/// 全局路由表：由模块清单自动生成，宿主不写死任何业务页面。
///
/// 导航模型是“启动器 + 独立全屏实例”：
/// - 首页是唯一常驻页面；
/// - 每个模块挂载在根 Navigator，push 全屏打开，拥有独立导航栈与返回语义；
/// - 所有子路由统一包一层 [ModuleGate]，实现首次进入时懒激活。
///
/// 模块之间不共享导航容器，避免沉浸式阅读被宿主底栏干扰，也避免模块
/// 感知宿主导航结构。
GoRouter createAppRouter({
  required ModuleRuntime runtime,
  String initialLocation = AppRoutes.workspace,
}) {
  return GoRouter(
    initialLocation: initialLocation,
    debugLogDiagnostics: kDebugMode,
    routes: <RouteBase>[
      GoRoute(
        path: AppRoutes.workspace,
        name: 'workspace',
        pageBuilder: (BuildContext context, GoRouterState state) =>
            buildAdaptivePage(
          key: state.pageKey,
          child: WorkspacePage(runtime: runtime),
        ),
      ),
      GoRoute(
        path: AppRoutes.login,
        name: 'login',
        pageBuilder: (BuildContext context, GoRouterState state) =>
            buildAdaptivePage(key: state.pageKey, child: const LoginPage()),
      ),
      for (final AppModule module in runtime.modules)
        GoRoute(
          path: module.manifest.routePrefix,
          name: module.manifest.id,
          pageBuilder: (BuildContext context, GoRouterState state) =>
              _buildModulePage(
            module: module,
            runtime: runtime,
            key: state.pageKey,
            builder: (BuildContext context) => module.buildEntry(context),
          ),
          routes: <RouteBase>[
            for (final ModuleRoute route in module.routes)
              _buildModuleSubRoute(module: module, runtime: runtime, route: route),
          ],
        ),
    ],
    errorBuilder: (BuildContext context, GoRouterState state) =>
        NotFoundPage(location: state.uri.toString()),
  );
}

GoRoute _buildModuleSubRoute({
  required AppModule module,
  required ModuleRuntime runtime,
  required ModuleRoute route,
}) {
  return GoRoute(
    path: route.relativePath,
    name: route.routeName(module.manifest.id),
    pageBuilder: (BuildContext context, GoRouterState state) => _buildModulePage(
      module: module,
      runtime: runtime,
      key: state.pageKey,
      builder: (BuildContext context) => route.builder(
        context,
        ModuleRouteContext(
          uri: state.uri,
          pathParameters: state.pathParameters,
        ),
      ),
    ),
  );
}

Page<void> _buildModulePage({
  required AppModule module,
  required ModuleRuntime runtime,
  required LocalKey key,
  required WidgetBuilder builder,
}) {
  return buildAdaptivePage(
    key: key,
    child: ModuleGate(module: module, runtime: runtime, builder: builder),
  );
}
