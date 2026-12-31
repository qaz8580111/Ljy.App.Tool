import 'package:app_core/app_core.dart';
import 'package:business_api/business_api.dart';
import 'package:feature_anniversary/feature_anniversary.dart';
import 'package:feature_attendance/feature_attendance.dart';
import 'package:feature_blog/feature_blog.dart';
import 'package:feature_files/feature_files.dart';
import 'package:feature_ledger/feature_ledger.dart';
import 'package:feature_live/feature_live.dart';
import 'package:feature_mortgage/feature_mortgage.dart';
import 'package:feature_oil/feature_oil.dart';
import 'package:feature_reader/feature_reader.dart';
import 'package:feature_soft_exam/feature_soft_exam.dart';
import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';

import 'app.dart';
import 'router/go_router_route_service.dart';
import 'router/host_router.dart';
import 'services/host_auth_service.dart';
import 'services/recent_apps_service.dart';

/// 启动流程：注册基础设施 -> 预加载指定模块 -> 装配路由 -> 运行宿主。
///
/// 接入业务时只需在 modules 列表追加模块实例，「全部应用」宫格会自动出现；
/// 模块以独立全屏页面 push 打开，宿主只保留首页一个常驻页面。
Future<void> bootstrap() async {
  WidgetsFlutterBinding.ensureInitialized();
  // 宿主全局默认锁定竖屏：除播放页全屏这类明确声明横屏的场景外，任何页面都不应横屏。
  await SystemChrome.setPreferredOrientations(<DeviceOrientation>[
    DeviceOrientation.portraitUp,
  ]);

  final ServiceLocator locator = ServiceLocator.instance;
  locator.registerSingleton<AppLogger>(const ConsoleAppLogger());
  locator.registerSingleton<AppEventBus>(AppEventBus());
  locator.registerSingleton<HostBridge>(HostBridge());
  // 版本号来自构建时写入 pubspec version 的平台元数据，全程只读一次。
  locator.registerSingleton<AppVersion>(await AppVersion.load());

  final HostAuthService auth = await HostAuthService.create();
  locator.registerSingleton<AuthService>(auth);

  final ModuleRuntime runtime = ModuleRuntime(
    locator,
    modules: const <AppModule>[
      ReaderModule(),
      AttendanceModule(),
      BlogModule(),
      FilesModule(),
      LedgerModule(),
      AnniversaryModule(),
      MortgageModule(),
      SoftExamModule(),
      OilModule(),
      LiveModule(),
    ],
  );
  await runtime.preload();

  final RecentAppsService recent = await RecentAppsService.create(
    availableIds: runtime.modules
        .map((AppModule module) => module.manifest.id)
        .toSet(),
  );
  locator.registerSingleton<RecentAppsService>(recent);

  final HostRouter hostRouter = HostRouter(runtime: runtime);
  locator.registerSingleton<RouteService>(
    GoRouterRouteService(() => hostRouter.router),
  );

  runApp(SuperApp(hostRouter: hostRouter));
}
