import 'package:app_core/app_core.dart';
import 'package:go_router/go_router.dart';

/// [RouteService] 的 go_router 实现，收敛所有模块的导航入口。
///
/// 路由实例会随「我的应用」变化被宿主重建，因此这里持有的是提供者而非实例本身。
class GoRouterRouteService implements RouteService {
  GoRouterRouteService(this._routerProvider);

  final GoRouter Function() _routerProvider;

  GoRouter get _router => _routerProvider();

  @override
  void go(String location, {Object? extra}) => _router.go(location, extra: extra);

  @override
  Future<T?> push<T extends Object?>(String location, {Object? extra}) =>
      _router.push<T>(location, extra: extra);

  @override
  void pop<T extends Object?>([T? result]) => _router.pop<T>(result);
}
