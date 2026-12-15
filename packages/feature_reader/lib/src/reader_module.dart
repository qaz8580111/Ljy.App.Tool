import 'package:app_core/app_core.dart';
import 'package:business_api/business_api.dart';
import 'package:material_ui/material_ui.dart';

import 'data/reader_api.dart';
import 'data/reader_api_impl.dart';
import 'data/reader_chapter_cache.dart';
import 'data/reader_storage.dart';
import 'domain/reader_repository.dart';
import 'presentation/home/reader_home_page.dart';
import 'presentation/reader/reader_page.dart';
import 'presentation/search/reader_search_page.dart';

/// 小说阅读模块：书架 / 搜索（应用内 tab）`/reader`、阅读器 `/reader/book/:bookId`。
class ReaderModule extends AppModule {
  const ReaderModule();

  @override
  ModuleManifest get manifest => const ModuleManifest(
        id: 'reader',
        title: '阅读',
        icon: Icons.menu_book_outlined,
        routePrefix: AppRoutes.reader,
        description: '小说书架与沉浸式阅读器',
        order: 10,
      );

  @override
  Widget buildEntry(BuildContext context) => const ReaderHomePage();

  @override
  List<ModuleRoute> get routes => <ModuleRoute>[
        ModuleRoute(
          path: '/search',
          name: 'search',
          builder: (BuildContext context, ModuleRouteContext routeContext) =>
              const ReaderSearchPage(),
        ),
        ModuleRoute(
          path: AppRoutes.readerBookRelative,
          name: 'book',
          builder: (BuildContext context, ModuleRouteContext routeContext) {
            final String raw =
                routeContext.uri.queryParameters['readChapter'] ?? '';
            return ReaderPage(
              bookId: routeContext.requireParam('bookId'),
              initialChapterIndex: int.tryParse(raw),
            );
          },
        ),
      ];

  @override
  Future<void> registerServices(ServiceLocator locator) async {
    final ReaderStorage storage = await ReaderStorage.create();
    final ReaderChapterCache cache = await ReaderChapterCache.create();
    locator.registerSingleton<ReaderStorage>(storage);
    locator.registerSingleton<ReaderChapterCache>(cache);
    locator.registerSingleton<ReaderApi>(ReaderApiImpl());
    locator.registerLazySingleton<ReaderRepository>(
      (ServiceLocator locator) => ReaderRepository(
        api: locator.locate<ReaderApi>(),
        storage: locator.locate<ReaderStorage>(),
        cache: locator.locate<ReaderChapterCache>(),
      ),
    );
  }
}
