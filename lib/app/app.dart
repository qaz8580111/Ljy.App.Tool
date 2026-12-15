import 'package:app_ui/app_ui.dart';
import 'package:cupertino_ui/cupertino_ui.dart' show GlobalCupertinoLocalizations;
// material_ui / cupertino_ui 各自导出了本地化代理，这里只补 GlobalWidgetsLocalizations，
// 避免同名类被同时导入产生 ambiguous_import。
import 'package:flutter_localizations/flutter_localizations.dart'
    hide GlobalMaterialLocalizations, GlobalCupertinoLocalizations;
import 'package:material_ui/material_ui.dart';

import 'router/host_router.dart';

/// 宿主 App：只负责主题与路由装配，不包含任何业务逻辑。
///
/// 路由表在启动时装配一次后不再变化，因此这里无需监听任何状态。
class SuperApp extends StatelessWidget {
  const SuperApp({super.key, required this.hostRouter});

  final HostRouter hostRouter;

  @override
  Widget build(BuildContext context) {
    return MaterialApp.router(
      title: '满灵',
      debugShowCheckedModeBanner: false,
      theme: AppTheme.light(),
      routerConfig: hostRouter.router,
      // 固定中文：iOS 导航栏返回文案、系统控件提示等才会显示为中文。
      locale: const Locale('zh', 'CN'),
      supportedLocales: const <Locale>[Locale('zh', 'CN'), Locale('en')],
      localizationsDelegates: const <LocalizationsDelegate<Object>>[
        GlobalMaterialLocalizations.delegate,
        GlobalWidgetsLocalizations.delegate,
        GlobalCupertinoLocalizations.delegate,
      ],
    );
  }
}
