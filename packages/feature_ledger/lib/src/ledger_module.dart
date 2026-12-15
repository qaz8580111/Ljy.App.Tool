import 'package:app_core/app_core.dart';
import 'package:app_ui/app_ui.dart';
import 'package:business_api/business_api.dart';
import 'package:material_ui/material_ui.dart';

import 'data/ledger_api.dart';
import 'data/ledger_api_impl.dart';
import 'data/ledger_storage.dart';
import 'domain/ledger_book_store.dart';
import 'domain/ledger_repository.dart';
import 'presentation/ledger_chart_page.dart';
import 'presentation/ledger_detail_page.dart';
import 'presentation/ledger_edit_page.dart';
import 'presentation/ledger_home_page.dart';

/// 理财记账模块：多账本记账、账单明细与收支统计。
class LedgerModule extends AppModule {
  const LedgerModule();

  @override
  ModuleManifest get manifest => const ModuleManifest(
    id: 'ledger',
    title: '记账',
    icon: Icons.account_balance_wallet_outlined,
    routePrefix: AppRoutes.ledger,
    description: '多账本记账与收支统计',
    order: 40,
  );

  @override
  Widget buildEntry(BuildContext context) => const LedgerHomePage();

  @override
  List<ModuleRoute> get routes => <ModuleRoute>[
    ModuleRoute(
      path: AppRoutes.ledgerEditRelative,
      name: 'edit',
      builder: (BuildContext context, ModuleRouteContext routeContext) =>
          LedgerEditPage(
            recordId: _parseId(routeContext.uri.queryParameters['id']),
          ),
    ),
    ModuleRoute(
      path: AppRoutes.ledgerDetailRelative,
      name: 'detail',
      builder: (BuildContext context, ModuleRouteContext routeContext) {
        final int? id = _parseId(routeContext['id']);
        if (id == null) {
          return AppPage(
            title: '账单详情',
            child: StateView(
              type: AppStateType.error,
              title: '账单不存在',
              message: '缺少有效的记录编号',
              actionLabel: '返回',
              onAction: () {
                final ServiceLocator locator = ServiceLocator.instance;
                if (locator.isRegistered<RouteService>()) {
                  locator.locate<RouteService>().pop<bool>(false);
                }
              },
            ),
          );
        }
        return LedgerDetailPage(recordId: id);
      },
    ),
    ModuleRoute(
      path: AppRoutes.ledgerChartRelative,
      name: 'chart',
      builder: (BuildContext context, ModuleRouteContext routeContext) =>
          const LedgerChartPage(),
    ),
  ];

  @override
  Future<void> registerServices(ServiceLocator locator) async {
    locator.registerLazySingleton<LedgerApi>((_) => LedgerApiImpl());
    locator.registerLazySingleton<LedgerRepository>(
      (ServiceLocator locator) =>
          LedgerRepository(api: locator.locate<LedgerApi>()),
    );
    locator.registerLazySingleton<LedgerBookStore>(
      (ServiceLocator locator) => LedgerBookStore(
        repository: locator.locate<LedgerRepository>(),
        storage: const LedgerStorage(),
      ),
    );
  }

  static int? _parseId(String? raw) {
    final int value = int.tryParse(raw?.trim() ?? '') ?? 0;
    return value > 0 ? value : null;
  }
}
