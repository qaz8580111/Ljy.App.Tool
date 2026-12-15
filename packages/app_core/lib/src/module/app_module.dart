import 'package:flutter/widgets.dart';

import '../di/service_locator.dart';
import 'module_manifest.dart';
import 'module_route.dart';

/// 业务模块统一协议（模块对宿主暴露的唯一入口）。
///
/// 模块实现类必须是无副作用的轻量对象：构造时不做 IO、不注册服务，
/// 真正的初始化放到 [registerServices]，由宿主在首次导航时触发。
abstract class AppModule {
  const AppModule();

  ModuleManifest get manifest;

  /// 模块根路径（如 `/reader`）对应的入口页面，宿主以全屏页面打开。
  Widget buildEntry(BuildContext context);

  /// 模块内部子路由。
  List<ModuleRoute> get routes => const <ModuleRoute>[];

  /// 注册模块自身的仓储、ViewModel 等依赖。
  /// 只能向 [locator] 注册契约层接口或模块私有类型。
  Future<void> registerServices(ServiceLocator locator) async {}

  /// 服务注册完成后的回调（预加载数据、恢复草稿等）。
  Future<void> onActivated() async {}

  Future<void> dispose() async {}
}
