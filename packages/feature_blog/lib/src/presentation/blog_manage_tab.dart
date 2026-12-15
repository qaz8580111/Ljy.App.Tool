import 'package:app_core/app_core.dart';
import 'package:app_ui/app_ui.dart';
import 'package:business_api/business_api.dart';
import 'package:material_ui/material_ui.dart';

import '../data/models/blog_models.dart';

/// 博客「管理」页：分类与标签的四个入口，点击后 push 对应的管理列表。
///
/// 分类数据与账号绑定，未登录时给登录引导，不渲染入口。
class BlogManageTab extends StatelessWidget {
  const BlogManageTab({super.key});

  static const List<_BlogTypeEntry> _entries = <_BlogTypeEntry>[
    _BlogTypeEntry(
      kind: BlogModuleKind.noteType,
      icon: Icons.folder_outlined,
      title: '博文分类',
      subtitle: '管理博文所属分类',
    ),
    _BlogTypeEntry(
      kind: BlogModuleKind.techType,
      icon: Icons.code,
      title: '技术类型',
      subtitle: '管理博文的技术标签',
    ),
    _BlogTypeEntry(
      kind: BlogModuleKind.tagType,
      icon: Icons.sell_outlined,
      title: '标签',
      subtitle: '管理博文的自定义标签',
    ),
    _BlogTypeEntry(
      kind: BlogModuleKind.fastNoteType,
      icon: Icons.label_outline,
      title: '随笔分类',
      subtitle: '管理随笔所属分类',
    ),
  ];

  @override
  Widget build(BuildContext context) {
    final ServiceLocator locator = ServiceLocator.instance;
    final AuthService auth = locator.locate<AuthService>();

    return AppPage(
      title: '管理',
      child: StreamBuilder<String?>(
        stream: auth.changes,
        initialData: auth.userId,
        builder: (BuildContext context, AsyncSnapshot<String?> snapshot) {
          if (snapshot.data == null) {
            return StateView(
              title: '登录后管理分类',
              message: '分类与标签跟随账号保存。',
              actionLabel: '去登录',
              onAction: () => locator.locate<RouteService>().push(AppRoutes.login),
            );
          }
          return ListView(
            padding: const EdgeInsets.fromLTRB(16, 16, 16, 32),
            children: <Widget>[
              AppCard(
                padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 6),
                child: Column(
                  children: <Widget>[
                    for (final _BlogTypeEntry entry in _entries)
                      ModuleTile(
                        icon: entry.icon,
                        title: entry.title,
                        subtitle: entry.subtitle,
                        accent: const Color(0xFF7C5CFF),
                        onTap: () => locator
                            .locate<RouteService>()
                            .push(AppRoutes.blogList(entry.kind.typeNo)),
                      ),
                  ],
                ),
              ),
            ],
          );
        },
      ),
    );
  }
}

class _BlogTypeEntry {
  const _BlogTypeEntry({
    required this.kind,
    required this.icon,
    required this.title,
    required this.subtitle,
  });

  final BlogModuleKind kind;
  final IconData icon;
  final String title;
  final String subtitle;
}
