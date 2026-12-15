/// 基础组件层（宿主容器核心）。
///
/// 只向下依赖 Flutter SDK，不感知任何具体业务模块。
library;

export 'src/app_version.dart';
export 'src/bridge/host_bridge.dart';
export 'src/di/service_locator.dart';
export 'src/events/app_event_bus.dart';
export 'src/log/app_logger.dart';
export 'src/module/app_module.dart';
export 'src/module/module_manifest.dart';
export 'src/module/module_route.dart';
export 'src/module/module_runtime.dart';
export 'src/routing/route_service.dart';
