import 'dart:async';

import 'package:app_core/app_core.dart';
import 'package:app_ui/app_ui.dart';
import 'package:material_ui/material_ui.dart';

import '../services/recent_apps_service.dart';

/// 工作台：宿主首页。
///
/// 结构：品牌卡 → 最近使用 → 全部应用。
/// 交互：点开任意应用即从首页 push 独立全屏页面，并自动记入「最近使用」；
/// 首页只依赖模块元信息（[ModuleManifest]），新增业务无需修改本页面。
class WorkspacePage extends StatelessWidget {
  const WorkspacePage({super.key, required this.runtime});

  final ModuleRuntime runtime;

  @override
  Widget build(BuildContext context) {
    final ServiceLocator locator = ServiceLocator.instance;
    final RouteService routes = locator.locate<RouteService>();
    final RecentAppsService recent = locator.locate<RecentAppsService>();
    final List<AppModule> modules = runtime.modules;

    return ListenableBuilder(
      listenable: recent,
      builder: (BuildContext context, Widget? child) {
        final List<AppModule> recentModules = <AppModule>[];
        for (final String id in recent.ids) {
          final AppModule? module = runtime.find(id);
          if (module != null) recentModules.add(module);
        }

        return AppPage(
          child: ListView(
            padding: const EdgeInsets.fromLTRB(16, 16, 16, 32),
            children: <Widget>[
              const _WelcomeCard(),
              const SizedBox(height: 24),
              const SectionHeader(title: '最近使用'),
              AppCard(
                padding: const EdgeInsets.fromLTRB(8, 18, 8, 16),
                child: recentModules.isEmpty
                    ? const _EmptyRecent()
                    : _AppGrid(
                        modules: recentModules,
                        onOpen: (AppModule module) =>
                            _openModule(routes, recent, module),
                      ),
              ),
              const SizedBox(height: 24),
              SectionHeader(
                title: '全部应用',
                trailing: Text(
                  '${modules.length} 个',
                  style: const TextStyle(
                    fontSize: 12,
                    color: Color(0xFF9A9AA1),
                  ),
                ),
              ),
              AppCard(
                padding: const EdgeInsets.fromLTRB(8, 18, 8, 16),
                child: modules.isEmpty
                    ? const _EmptyGrid()
                    : _AppGrid(
                        modules: modules,
                        onOpen: (AppModule module) =>
                            _openModule(routes, recent, module),
                      ),
              ),
              const SizedBox(height: 20),
              // 版本号跟随宿主 pubspec，出口唯一，便于用户报障时对照。
              const Center(child: _VersionLabel()),
            ],
          ),
        );
      },
    );
  }
}

/// 打开模块：统一从首页 push 全屏页面，拥有独立导航栈与 iOS 侧滑返回。
///
/// 先记录最近使用再跳转；不等待落盘，避免点击到转场之间产生可感知延迟。
void _openModule(RouteService routes, RecentAppsService recent, AppModule module) {
  unawaited(recent.record(module.manifest.id));
  routes.push<void>(module.manifest.routePrefix);
}

/// 应用宫格：最近使用与全部应用共用同一套布局与点击行为。
class _AppGrid extends StatelessWidget {
  const _AppGrid({required this.modules, required this.onOpen});

  final List<AppModule> modules;
  final ValueChanged<AppModule> onOpen;

  @override
  Widget build(BuildContext context) {
    return GridView.count(
      crossAxisCount: 4,
      shrinkWrap: true,
      physics: const NeverScrollableScrollPhysics(),
      mainAxisSpacing: 18,
      crossAxisSpacing: 4,
      childAspectRatio: 0.86,
      children: <Widget>[
        for (final AppModule module in modules)
          ModuleGridTile(
            icon: module.manifest.icon,
            title: module.manifest.title,
            onTap: () => onOpen(module),
          ),
      ],
    );
  }
}

/// 最近使用为空时的引导态：高度与一行宫格齐平，避免首页跳动。
class _EmptyRecent extends StatelessWidget {
  const _EmptyRecent();

  @override
  Widget build(BuildContext context) {
    return const SizedBox(
      height: 88,
      child: Center(
        child: Text(
          '打开过的应用会出现在这里',
          style: TextStyle(fontSize: 13, color: Color(0xFF9A9AA1)),
        ),
      ),
    );
  }
}

/// 框架态占位：用一条宫格展示业务位布局，接入模块后自动替换。
class _EmptyGrid extends StatelessWidget {
  const _EmptyGrid();

  @override
  Widget build(BuildContext context) {
    return GridView.count(
      crossAxisCount: 4,
      shrinkWrap: true,
      physics: const NeverScrollableScrollPhysics(),
      mainAxisSpacing: 18,
      crossAxisSpacing: 4,
      childAspectRatio: 0.86,
      children: <Widget>[
        for (int i = 0; i < 4; i++) const _EmptySlot(),
      ],
    );
  }
}

class _EmptySlot extends StatelessWidget {
  const _EmptySlot();

  @override
  Widget build(BuildContext context) {
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: <Widget>[
        Container(
          width: 48,
          height: 48,
          decoration: BoxDecoration(
            color: const Color(0xFFF7F8FA),
            borderRadius: BorderRadius.circular(16),
            border: Border.all(color: const Color(0xFFE6E7EB)),
          ),
          child: const Icon(
            Icons.add_rounded,
            size: 22,
            color: Color(0xFFC4C4CB),
          ),
        ),
        const SizedBox(height: 8),
        const Text(
          '业务位',
          style: TextStyle(fontSize: 12, color: Color(0xFFB0B0B8)),
        ),
      ],
    );
  }
}

/// 品牌卡：左侧名称 + 标语两行，右侧品牌标记，底色径向光晕填补右侧留白。
///
/// 间距规则：名称与标语 10px（小于正文行距，形成一组），标题字距 1、标语字距 0.5，
/// 让两行左边缘对齐又能分辨层级；标语不再重复应用名，避免同词连读。
class _WelcomeCard extends StatelessWidget {
  const _WelcomeCard();

  @override
  Widget build(BuildContext context) {
    return Container(
      clipBehavior: Clip.antiAlias,
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(20),
        gradient: const LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: <Color>[Color(0xFF1F57E8), Color(0xFF4C86FF)],
        ),
      ),
      child: Stack(
        children: <Widget>[
          Positioned(
            right: -36,
            top: -56,
            child: Container(
              width: 168,
              height: 168,
              decoration: const BoxDecoration(
                shape: BoxShape.circle,
                gradient: RadialGradient(
                  colors: <Color>[Color(0x33FFFFFF), Color(0x00FFFFFF)],
                ),
              ),
            ),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(22, 24, 22, 24),
            child: Row(
              children: <Widget>[
                const Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    mainAxisSize: MainAxisSize.min,
                    children: <Widget>[
                      Text(
                        '满灵',
                        style: TextStyle(
                          fontSize: 26,
                          height: 1.15,
                          letterSpacing: 1,
                          fontWeight: FontWeight.w700,
                          color: Colors.white,
                        ),
                      ),
                      SizedBox(height: 10),
                      Text(
                        '真的蛮灵的',
                        style: TextStyle(
                          fontSize: 13,
                          height: 1.4,
                          letterSpacing: 0.5,
                          color: Color(0xB3FFFFFF),
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(width: 16),
                Container(
                  width: 56,
                  height: 56,
                  alignment: Alignment.center,
                  decoration: BoxDecoration(
                    color: const Color(0x26FFFFFF),
                    borderRadius: BorderRadius.circular(18),
                    border: Border.all(color: const Color(0x33FFFFFF)),
                  ),
                  child: const Text(
                    '灵',
                    style: TextStyle(
                      fontSize: 26,
                      height: 1,
                      fontWeight: FontWeight.w700,
                      color: Colors.white,
                    ),
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

/// 首页底部信息：版本号 + 品牌名。
///
/// 版本号取自平台包元数据（构建时由根 pubspec 的 `version:` 写入），
/// 因此发版只改 pubspec 一处；读取失败时整行隐藏，不展示占位文案。
/// 分隔点用绘制的小圆点而非文字符号，避免依赖字体、跨平台渲染一致。
class _VersionLabel extends StatelessWidget {
  const _VersionLabel();

  static const Color _textColor = Color(0xFFB0B0B8);
  static const Color _dotColor = Color(0xFFCDCDD4);

  @override
  Widget build(BuildContext context) {
    final String label = ServiceLocator.instance.locate<AppVersion>().label;
    if (label.isEmpty) return const SizedBox.shrink();

    return Row(
      mainAxisSize: MainAxisSize.min,
      children: <Widget>[
        Text(
          label,
          style: const TextStyle(
            fontSize: 12,
            height: 1.4,
            letterSpacing: 0.4,
            color: _textColor,
          ),
        ),
        const SizedBox(width: 7),
        const DecoratedBox(
          decoration: BoxDecoration(
            color: _dotColor,
            shape: BoxShape.circle,
          ),
          child: SizedBox(width: 3, height: 3),
        ),
        const SizedBox(width: 7),
        const Text(
          '码上柳言',
          style: TextStyle(
            fontSize: 12,
            height: 1.4,
            letterSpacing: 1.2,
            color: _textColor,
          ),
        ),
      ],
    );
  }
}
