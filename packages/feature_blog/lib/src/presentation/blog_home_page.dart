import 'package:app_ui/app_ui.dart';
import 'package:material_ui/material_ui.dart';

import '../data/models/blog_models.dart';
import 'blog_list_page.dart';
import 'blog_manage_tab.dart';

/// 博客应用首页：博文 / 随笔 / 日志 / 管理 四个一级页面。
///
/// 入口分配原则：
/// - 三个内容形态各占一个 tab，打开即进入列表，省掉「中心页 → 二级列表」一跳；
/// - 分类与标签属于低频配置项，收敛到「管理」tab，避免占用一级导航；
/// - 列表页内的新建、编辑、详情仍是 push 全屏页面，不占用 tab。
class BlogHomePage extends StatelessWidget {
  const BlogHomePage({super.key});

  @override
  Widget build(BuildContext context) {
    return AppTabScaffold(
      items: <AppTabItem>[
        AppTabItem(
          label: '博文',
          icon: Icons.article_outlined,
          activeIcon: Icons.article,
        ),
        AppTabItem(label: '随笔', icon: Icons.edit_note),
        AppTabItem(
          label: '日志',
          icon: Icons.today_outlined,
          activeIcon: Icons.today,
        ),
        AppTabItem(
          label: '管理',
          icon: Icons.folder_outlined,
          activeIcon: Icons.folder,
        ),
      ],
      children: <Widget>[
        BlogListPage(kind: BlogModuleKind.article),
        BlogListPage(kind: BlogModuleKind.fastNote),
        BlogListPage(kind: BlogModuleKind.diary),
        BlogManageTab(),
      ],
    );
  }
}
