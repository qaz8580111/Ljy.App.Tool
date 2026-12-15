import 'package:app_core/app_core.dart';
import 'package:app_ui/app_ui.dart';
import 'package:business_api/business_api.dart';
import 'package:material_ui/material_ui.dart';

import 'data/blog_api.dart';
import 'data/blog_api_impl.dart';
import 'data/models/blog_models.dart';
import 'domain/blog_repository.dart';
import 'presentation/blog_detail_page.dart';
import 'presentation/blog_home_page.dart';
import 'presentation/blog_list_page.dart';
import 'presentation/edit/blog_article_edit_page.dart';
import 'presentation/edit/blog_note_edit_page.dart';
import 'presentation/edit/blog_type_edit_page.dart';

/// 个人博客模块：首页 `/blog` 为「博文 / 随笔 / 日志 / 管理」四 tab，列表与编辑为 push 页面。
class BlogModule extends AppModule {
  const BlogModule();

  @override
  ModuleManifest get manifest => const ModuleManifest(
        id: 'blog',
        title: '博客',
        icon: Icons.article_outlined,
        routePrefix: AppRoutes.blog,
        description: '博文、随笔与日志的个人博客',
        order: 30,
      );

  @override
  Widget buildEntry(BuildContext context) => const BlogHomePage();

  @override
  List<ModuleRoute> get routes => <ModuleRoute>[
        ModuleRoute(
          path: AppRoutes.blogListRelative,
          name: 'list',
          builder: (BuildContext context, ModuleRouteContext routeContext) {
            final String raw = routeContext.requireParam('type');
            final BlogModuleKind? kind = _kind(raw);
            if (kind == null) return _BlogInvalidPage(type: raw);
            return BlogListPage(kind: kind);
          },
        ),
        ModuleRoute(
          path: AppRoutes.blogDetailRelative,
          name: 'detail',
          builder: (BuildContext context, ModuleRouteContext routeContext) {
            final String rawType = routeContext.requireParam('type');
            final String rawId = routeContext.requireParam('id');
            final BlogModuleKind? kind = _kind(rawType);
            final int? id = int.tryParse(rawId);
            if (kind == null || !kind.isContent || id == null) {
              return _BlogInvalidPage(type: rawType);
            }
            return BlogDetailPage(kind: kind, id: id);
          },
        ),
        ModuleRoute(
          path: AppRoutes.blogEditRelative,
          name: 'articleEdit',
          builder: (BuildContext context, ModuleRouteContext routeContext) {
            return BlogArticleEditPage(
              articleId: int.tryParse(
                routeContext.uri.queryParameters['id'] ?? '',
              ),
            );
          },
        ),
        ModuleRoute(
          path: AppRoutes.blogNoteEditRelative,
          name: 'noteEdit',
          builder: (BuildContext context, ModuleRouteContext routeContext) {
            final String rawType =
                routeContext.uri.queryParameters['type'] ?? '';
            final BlogModuleKind? kind = _kind(rawType);
            if (kind == null || !kind.isNote) {
              return _BlogInvalidPage(type: rawType);
            }
            return BlogNoteEditPage(
              kind: kind,
              noteId: int.tryParse(
                routeContext.uri.queryParameters['id'] ?? '',
              ),
            );
          },
        ),
        ModuleRoute(
          path: AppRoutes.blogTypeEditRelative,
          name: 'typeEdit',
          builder: (BuildContext context, ModuleRouteContext routeContext) {
            final String rawType =
                routeContext.uri.queryParameters['type'] ?? '';
            final BlogModuleKind? kind = _kind(rawType);
            if (kind == null || !kind.isType) {
              return _BlogInvalidPage(type: rawType);
            }
            return BlogTypeEditPage(
              kind: kind,
              typeId: int.tryParse(
                routeContext.uri.queryParameters['id'] ?? '',
              ),
            );
          },
        ),
      ];

  @override
  Future<void> registerServices(ServiceLocator locator) async {
    locator.registerSingleton<BlogApi>(BlogApiImpl());
    locator.registerLazySingleton<BlogRepository>(
      (ServiceLocator locator) =>
          BlogRepository(api: locator.locate<BlogApi>()),
    );
  }

  static BlogModuleKind? _kind(String raw) =>
      blogModuleFromTypeNo(int.tryParse(raw) ?? -1);
}

class _BlogInvalidPage extends StatelessWidget {
  const _BlogInvalidPage({required this.type});

  final String type;

  @override
  Widget build(BuildContext context) {
    return AppPage(
      title: '博客',
      child: StateView(
        title: '链接已失效',
        message: '未知的业务类型：$type',
      ),
    );
  }
}
