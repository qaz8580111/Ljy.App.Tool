import 'package:app_core/app_core.dart';
import 'package:go_router/go_router.dart';

import 'app_router.dart';

/// 路由持有者：把模块清单装配成唯一的 [GoRouter] 实例。
///
/// 导航模型是“启动器 + 独立全屏应用”，路由表只与模块清单有关，
/// 与「我的应用」的增删排序无关，因此这里只构造一次并长期持有。
class HostRouter {
  HostRouter({required this.runtime}) {
    _router = createAppRouter(runtime: runtime);
  }

  final ModuleRuntime runtime;

  late final GoRouter _router;

  GoRouter get router => _router;

  void dispose() => _router.dispose();
}
