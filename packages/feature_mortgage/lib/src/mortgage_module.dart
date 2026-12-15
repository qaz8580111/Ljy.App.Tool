import 'package:app_core/app_core.dart';
import 'package:business_api/business_api.dart';
import 'package:material_ui/material_ui.dart';

import 'data/mortgage_api.dart';
import 'data/mortgage_api_impl.dart';
import 'domain/mortgage_repository.dart';
import 'presentation/mortgage_page.dart';

/// 房贷模块：单页工具型业务，无子路由、无跨模块依赖。
class MortgageModule extends AppModule {
  const MortgageModule();

  @override
  ModuleManifest get manifest => const ModuleManifest(
    id: 'mortgage',
    title: '房贷',
    icon: Icons.home_work_rounded,
    routePrefix: AppRoutes.mortgage,
    description: '等额本息月供测算',
    order: 60,
  );

  @override
  Widget buildEntry(BuildContext context) => const MortgagePage();

  @override
  Future<void> registerServices(ServiceLocator locator) async {
    locator.registerLazySingleton<MortgageApi>(
      (ServiceLocator locator) => MortgageApiImpl(),
    );
    locator.registerLazySingleton<MortgageRepository>(
      (ServiceLocator locator) =>
          MortgageRepository(locator.locate<MortgageApi>()),
    );
  }
}
