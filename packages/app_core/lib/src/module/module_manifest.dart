import 'package:flutter/widgets.dart';

/// 模块元信息。宿主只依赖它就能完成：
/// Tab 渲染、路由表注册、工作台入口展示，而无需 import 模块内部代码。
@immutable
class ModuleManifest {
  const ModuleManifest({
    required this.id,
    required this.title,
    required this.icon,
    required this.routePrefix,
    this.description = '',
    this.preload = false,
    this.order = 100,
  }) : assert(id != '', '模块 id 不能为空');

  /// 全局唯一标识，同时作为路由命名空间，例如 `reader`。
  final String id;

  final String title;

  final IconData icon;

  /// 模块 URL 前缀，例如 `/reader`。
  final String routePrefix;

  final String description;

  /// 是否在启动时激活（注册服务）。默认 false，首次进入时才激活。
  final bool preload;

  /// 「全部应用」宫格排序，数值越小越靠前。
  final int order;
}
