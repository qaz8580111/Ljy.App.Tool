import 'package:app_core/app_core.dart';
import 'package:business_api/business_api.dart';
import 'package:material_ui/material_ui.dart';

import 'presentation/anniversary_page.dart';

/// 纪念日模块：纯本地计算，没有接口、子路由与跨模块依赖。
///
/// 只作为「全部应用」入口展示，点击后由宿主推入
/// [AppRoutes.anniversary] 对应的页面；是否进入底部 Tab 由用户决定。
class AnniversaryModule extends AppModule {
  const AnniversaryModule();

  @override
  ModuleManifest get manifest => const ModuleManifest(
    id: 'anniversary',
    title: '纪念日',
    icon: Icons.favorite_rounded,
    routePrefix: AppRoutes.anniversary,
    description: '在一起天数与生日、相恋实时倒计时',
    order: 50,
  );

  @override
  Widget buildEntry(BuildContext context) => const AnniversaryPage();
}
