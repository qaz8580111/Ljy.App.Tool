import 'package:app_ui/app_ui.dart';
import 'package:material_ui/material_ui.dart';

import '../bookshelf/reader_bookshelf_page.dart';
import '../search/reader_search_page.dart';

/// 阅读应用首页：书架 / 搜索 两个一级页面。
///
/// 每个 tab 内部仍是标准 [AppPage]，返回入口、标题与安全区规范与单页应用一致；
/// 搜索「加入书架」后切回书架并触发一次静默刷新。
class ReaderHomePage extends StatefulWidget {
  const ReaderHomePage({super.key});

  @override
  State<ReaderHomePage> createState() => _ReaderHomePageState();
}

class _ReaderHomePageState extends State<ReaderHomePage> {
  final AppTabController _tabs = AppTabController();
  final ValueNotifier<int> _shelfRefresh = ValueNotifier<int>(0);

  @override
  void initState() {
    super.initState();
    _tabs.addListener(_onTabChanged);
  }

  @override
  void dispose() {
    _tabs.removeListener(_onTabChanged);
    _tabs.dispose();
    _shelfRefresh.dispose();
    super.dispose();
  }

  /// 每次切回书架都静默刷新，保证阅读进度是刚才阅读后的最新值。
  void _onTabChanged() {
    if (_tabs.index == 0) _shelfRefresh.value++;
  }

  @override
  Widget build(BuildContext context) {
    return AppTabScaffold(
      controller: _tabs,
      items: const <AppTabItem>[
        AppTabItem(
          label: '书架',
          icon: Icons.menu_book_outlined,
          activeIcon: Icons.menu_book,
        ),
        AppTabItem(label: '搜索', icon: Icons.search_outlined),
      ],
      children: <Widget>[
        ReaderBookshelfPage(
          onRequestSearch: () => _tabs.select(1),
          refreshSignal: _shelfRefresh,
        ),
        ReaderSearchPage(onAddedToShelf: () => _tabs.select(0)),
      ],
    );
  }
}
