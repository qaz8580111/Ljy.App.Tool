import 'package:cupertino_ui/cupertino_ui.dart';
import 'package:material_ui/material_ui.dart';

import '../theme/app_theme.dart';

/// 底部导航的一项。
class AppTabItem {
  const AppTabItem({
    required this.label,
    required this.icon,
    this.activeIcon,
  });

  final String label;
  final IconData icon;

  /// 选中态图标，未指定时复用 [icon]。
  final IconData? activeIcon;
}

/// 底部导航控制器：供页内跨 tab 跳转使用（如书架空态点「去搜索」）。
class AppTabController extends ChangeNotifier {
  AppTabController({int initialIndex = 0}) : _index = initialIndex;

  int _index;

  int get index => _index;

  void select(int value) {
    if (value == _index) return;
    _index = value;
    notifyListeners();
  }
}

/// 带底部导航的应用内页面容器。
///
/// 使用边界：
/// - 适用于「一个应用内部有多个一级页面」的场景（如阅读的书架 / 搜索）；
/// - 每个 tab 内部仍用 [AppPage] 提供各自的导航栏与返回入口，
///   因此返回箭头、标题居中等规范与单页应用完全一致；
/// - 底部安全区由本组件统一消费，tab 内部页面不要再叠加底部间距；
/// - tab 懒构建：只有被访问过的 tab 才会创建页面，切走再切回不重建、不丢状态。
class AppTabScaffold extends StatefulWidget {
  const AppTabScaffold({
    super.key,
    required this.items,
    required this.children,
    this.controller,
    this.initialIndex = 0,
    this.backgroundColor,
  }) : assert(items.length == children.length, 'Tab 数量与页面数量必须一致');

  final List<AppTabItem> items;
  final List<Widget> children;

  /// 需要从页面内部切换 tab 时传入；不传时由组件自己持有。
  final AppTabController? controller;
  final int initialIndex;
  final Color? backgroundColor;

  @override
  State<AppTabScaffold> createState() => _AppTabScaffoldState();
}

class _AppTabScaffoldState extends State<AppTabScaffold> {
  AppTabController? _owned;

  /// 已访问过的 tab 下标：未访问的 tab 只占位不构建，避免一次性触发所有 page 的初始化请求。
  final Set<int> _visited = <int>{};

  AppTabController get _tabs => widget.controller ?? _owned!;

  @override
  void initState() {
    super.initState();
    if (widget.controller == null) {
      _owned = AppTabController(initialIndex: widget.initialIndex);
    }
  }

  @override
  void dispose() {
    _owned?.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: _tabs,
      builder: (BuildContext context, Widget? _) {
        final bool isIOS = Theme.of(context).platform == TargetPlatform.iOS;
        final int index = _tabs.index;
        _visited.add(index);
        return Scaffold(
          backgroundColor: widget.backgroundColor ?? AppTheme.pageBackground,
          // 底部安全区由 tab bar 统一处理，避免 tab 内页面再叠加一层。
          body: MediaQuery.removePadding(
            context: context,
            removeBottom: true,
            child: IndexedStack(
              index: index,
              // 懒构建：未访问过的 tab 用空占位，首次切换该 tab 时才创建页面。
              children: List<Widget>.generate(
                widget.children.length,
                (int i) => _visited.contains(i)
                    ? widget.children[i]
                    : const SizedBox.shrink(),
                growable: false,
              ),
            ),
          ),
          // 必须放在 bottomNavigationBar：Scaffold 会把 floating SnackBar
          // 定位在它上方；若塞进 body，SnackBar 会贴在屏幕底部盖住导航栏。
          bottomNavigationBar: DecoratedBox(
            decoration: const BoxDecoration(
              color: Colors.white,
              border: Border(
                top: BorderSide(color: Color(0x14000000), width: 0.5),
              ),
            ),
            child: isIOS
                ? _buildCupertinoBar(index)
                : SafeArea(top: false, child: _buildMaterialBar(index)),
          ),
        );
      },
    );
  }

  Widget _buildCupertinoBar(int index) {
    return CupertinoTabBar(
      currentIndex: index,
      onTap: _tabs.select,
      backgroundColor: Colors.white,
      activeColor: AppTheme.seed,
      inactiveColor: const Color(0xFF8A8A91),
      iconSize: 26,
      // 顶部分割线已由外层 DecoratedBox 提供。
      border: null,
      items: widget.items
          .map(
            (AppTabItem item) => BottomNavigationBarItem(
              icon: Icon(item.icon),
              activeIcon: Icon(item.activeIcon ?? item.icon),
              label: item.label,
            ),
          )
          .toList(growable: false),
    );
  }

  Widget _buildMaterialBar(int index) {
    return NavigationBar(
      selectedIndex: index,
      onDestinationSelected: _tabs.select,
      height: 60,
      elevation: 0,
      backgroundColor: Colors.white,
      surfaceTintColor: Colors.transparent,
      indicatorColor: AppTheme.seed.withValues(alpha: 0.12),
      labelBehavior: NavigationDestinationLabelBehavior.alwaysShow,
      destinations: widget.items
          .map(
            (AppTabItem item) => NavigationDestination(
              icon: Icon(item.icon),
              selectedIcon: Icon(item.activeIcon ?? item.icon),
              label: item.label,
            ),
          )
          .toList(growable: false),
    );
  }
}
