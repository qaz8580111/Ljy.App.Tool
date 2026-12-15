import 'package:cupertino_ui/cupertino_ui.dart';
import 'package:flutter/foundation.dart';
import 'package:material_ui/material_ui.dart';

/// iOS 使用 [CupertinoPage]，保留系统级边缘侧滑返回手势；
/// 其他平台使用 Material 转场。
///
/// 注意：页面内如出现“未保存表单”等需要拦截返回的场景，使用
/// `PopScope(canPop: false)`，不要自行屏蔽手势，否则会与原生认知冲突。
Page<void> buildAdaptivePage({required LocalKey key, required Widget child}) {
  if (defaultTargetPlatform == TargetPlatform.iOS) {
    return CupertinoPage<void>(key: key, child: child);
  }
  return MaterialPage<void>(key: key, child: child);
}
