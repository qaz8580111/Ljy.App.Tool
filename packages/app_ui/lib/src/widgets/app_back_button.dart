import 'package:cupertino_ui/cupertino_ui.dart';
import 'package:material_ui/material_ui.dart';

/// 统一返回按钮：所有自绘头部的页面都必须用它，禁止另写箭头图标。
///
/// 使用边界：
/// - 标准页面（白色/分组背景导航栏）请直接用 [AppPage]，返回入口由导航栈
///   自动提供，不需要本组件；
/// - 沉浸式、渐变或深色自绘头部（如房贷、记账、阅读）使用本组件，
///   保证图标尺寸、命中区与返回语义在所有模块中一致。
///
/// 未显式传 [onPressed] 时默认执行 [Navigator.maybePop]，与系统返回一致。
class AppBackButton extends StatelessWidget {
  const AppBackButton({
    super.key,
    this.color,
    this.onPressed,
    this.semanticLabel = '返回',
  });

  /// 统一点击热区边长（iOS HIG 要求可点击元素不小于 44×44）。
  static const double hitSize = 44;

  /// 统一图标尺寸：比 Material 默认 24 更收敛，与 iOS 导航栏观感接近。
  static const double iconSize = 18;

  final Color? color;
  final VoidCallback? onPressed;
  final String semanticLabel;

  @override
  Widget build(BuildContext context) {
    final bool isIOS = Theme.of(context).platform == TargetPlatform.iOS;
    final Color resolved = color ?? CupertinoColors.label.resolveFrom(context);

    return Semantics(
      button: true,
      label: semanticLabel,
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: onPressed ?? () => Navigator.of(context).maybePop(),
        child: SizedBox(
          width: hitSize,
          height: hitSize,
          child: Icon(
            isIOS ? CupertinoIcons.back : Icons.arrow_back,
            size: iconSize,
            color: resolved,
          ),
        ),
      ),
    );
  }
}
