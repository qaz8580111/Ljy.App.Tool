import 'package:app_core/app_core.dart';
import 'package:app_ui/app_ui.dart';
import 'package:business_api/business_api.dart';
import 'package:material_ui/material_ui.dart';

import 'data/network/sys_dic_live_source_repository.dart';
import 'data/renderer/webview_page_renderer.dart';
import 'data/repositories/live_stream_repository_impl.dart';
import 'data/resolver/proxy_page_media_resolver.dart';
import 'data/scraper/adapter_registry.dart';
import 'data/scraper/anlan_match_scraper.dart';
import 'data/scraper/generic_match_scraper.dart';
import 'data/scraper/jytv_match_scraper.dart';
import 'data/scraper/stream_prober.dart';
import 'data/session/live_session_store.dart';
import 'data/sniffer/webview_stream_sniffer.dart';
import 'data/storage/live_local_store.dart';
import 'domain/entities/live_match.dart';
import 'domain/repositories/live_site_repository.dart';
import 'domain/repositories/live_source_options_repository.dart';
import 'domain/repositories/live_stream_repository.dart';
import 'domain/services/match_scraper.dart';
import 'domain/services/page_media_resolver.dart';
import 'domain/services/page_renderer.dart';
import 'domain/services/stream_sniffer.dart';
import 'presentation/live_home_page.dart';
import 'presentation/live_sniffer_page.dart';
import 'presentation/live_sources_page.dart';
import 'presentation/player_page.dart';
import 'utils/live_theme.dart';

/// 直播模块：输入聚合站 → 场次 → 多源线路 → 极简播放。
///
/// 模块只依赖基础层与契约层，不内置任何站点规则与线路地址；
/// 抓取与播放全部在运行时由用户输入的站点驱动，数据仅保存在本机。
class LiveModule extends AppModule {
  const LiveModule();

  @override
  ModuleManifest get manifest => const ModuleManifest(
    id: 'live',
    title: '直播',
    icon: Icons.live_tv_outlined,
    routePrefix: AppRoutes.live,
    description: '聚合直播源与极简播放',
    order: 90,
  );

  @override
  Widget buildEntry(BuildContext context) => const LiveHomePage();

  @override
  List<ModuleRoute> get routes => <ModuleRoute>[
    ModuleRoute(
      path: AppRoutes.liveSourcesRelative,
      name: 'sources',
      builder: (BuildContext context, ModuleRouteContext routeContext) {
        final LiveMatch? match = _matchFromQuery(
          routeContext.uri.queryParameters,
        );
        if (match == null) {
          return const _LiveInvalidPage(
            title: '线路',
            message: '缺少场次地址，请返回重新选择',
          );
        }
        return LiveSourcesPage(match: match);
      },
    ),
    ModuleRoute(
      path: AppRoutes.liveSnifferRelative,
      name: 'sniffer',
      builder: (BuildContext context, ModuleRouteContext routeContext) {
        final LiveMatch? match = _matchFromQuery(
          routeContext.uri.queryParameters,
        );
        if (match == null) {
          return const _LiveInvalidPage(
            title: '手动捕获',
            message: '缺少场次地址，请返回重新选择',
          );
        }
        return LiveSnifferPage(match: match);
      },
    ),
    ModuleRoute(
      path: AppRoutes.livePlayerRelative,
      name: 'player',
      builder: (BuildContext context, ModuleRouteContext routeContext) {
        final int index =
            int.tryParse(routeContext.uri.queryParameters['index'] ?? '') ?? 0;
        return PlayerPage(startIndex: index);
      },
    ),
  ];

  LiveMatch? _matchFromQuery(Map<String, String> query) {
    final String matchUrl = query['matchUrl']?.trim() ?? '';
    if (matchUrl.isEmpty) return null;
    final String title = query['title']?.trim() ?? '';
    return LiveMatch(
      id: matchUrl,
      title: title.isEmpty ? '场次' : title,
      detailUrl: matchUrl,
      origin: Uri.tryParse(matchUrl)?.host ?? '',
    );
  }

  @override
  Future<void> registerServices(ServiceLocator locator) async {
    locator.registerLazySingleton<PageRenderer>(
      (ServiceLocator locator) => const WebViewPageRenderer(),
    );
    locator.registerLazySingleton<MatchScraper>(
      (ServiceLocator locator) => GenericMatchScraper(
        renderer: locator.locate<PageRenderer>(),
      ),
    );
    locator.registerLazySingleton<AdapterRegistry>(
      (ServiceLocator locator) => AdapterRegistry(<MatchScraper>[
        AnlanMatchScraper(),
        JytvMatchScraper(renderer: locator.locate<PageRenderer>()),
      ]),
    );
    locator.registerLazySingleton<StreamProber>(
      (ServiceLocator locator) => StreamProber(),
    );
    locator.registerLazySingleton<StreamSniffer>(
      (ServiceLocator locator) => const WebViewStreamSniffer(),
    );
    locator.registerLazySingleton<PageMediaResolver>(
      (ServiceLocator locator) => ProxyPageMediaResolver(),
    );
    locator.registerLazySingleton<LiveSiteRepository>(
      (ServiceLocator locator) => LiveLocalStore(),
    );
    locator.registerLazySingleton<LiveSourceOptionsRepository>(
      (ServiceLocator locator) => SysDicLiveSourceRepository(),
    );
    locator.registerLazySingleton<LiveStreamRepository>(
      (ServiceLocator locator) => LiveStreamRepositoryImpl(
        adapters: locator.locate<AdapterRegistry>(),
        fallbackScraper: locator.locate<MatchScraper>(),
        prober: locator.locate<StreamProber>(),
        siteRepository: locator.locate<LiveSiteRepository>(),
      ),
    );
    locator.registerSingleton<LiveSessionStore>(LiveSessionStore());
  }
}

class _LiveInvalidPage extends StatelessWidget {
  const _LiveInvalidPage({required this.title, required this.message});

  final String title;
  final String message;

  @override
  Widget build(BuildContext context) {
    return AppPage(
      title: title,
      backgroundColor: LiveColors.bg,
      navigationBarColor: Colors.white,
      child: StateView(
        type: AppStateType.error,
        title: '无法打开页面',
        message: message,
      ),
    );
  }
}
