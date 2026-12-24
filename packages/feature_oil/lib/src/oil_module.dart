import 'package:app_core/app_core.dart';
import 'package:business_api/business_api.dart';
import 'package:material_ui/material_ui.dart';

import 'data/oil_api.dart';
import 'data/oil_api_impl.dart';
import 'domain/oil_repository.dart';
import 'presentation/oil_page.dart';

/// 油价模块：单页工具型业务，无子路由、无跨模块依赖。
///
/// 接口为匿名 GET，不需要登录态；数据只在进入与下拉刷新时请求一次。
class OilModule extends AppModule {
  const OilModule();

  @override
  ModuleManifest get manifest => const ModuleManifest(
    id: 'oil',
    title: '油价',
    icon: Icons.local_gas_station_outlined,
    routePrefix: AppRoutes.oil,
    description: '今日油价与调价预测',
    order: 80,
  );

  @override
  Widget buildEntry(BuildContext context) => const OilPage();

  @override
  Future<void> registerServices(ServiceLocator locator) async {
    locator.registerLazySingleton<OilApi>(
      (ServiceLocator locator) => OilApiImpl(),
    );
    locator.registerLazySingleton<OilRepository>(
      (ServiceLocator locator) =>
          OilRepository(locator.locate<OilApi>()),
    );
  }
}
