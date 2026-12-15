import 'dart:async';
import 'dart:ui' show ImageFilter;

import 'package:material_ui/material_ui.dart';

/// 轻量 Toast：用 Overlay 实现，不依赖 Scaffold / ScaffoldMessenger。
///
/// iOS 下页面是 `CupertinoPageScaffold`，没有 Scaffold 时 `SnackBar` 无法展示，
/// 因此记账模块统一使用这里的 Toast，保证两端表现一致。
void ledgerToast(BuildContext context, String message) {
  final String text = message.trim();
  if (text.isEmpty) return;
  final OverlayState? overlay = Overlay.maybeOf(context, rootOverlay: true);
  if (overlay == null) return;

  late OverlayEntry entry;
  entry = OverlayEntry(
    builder: (BuildContext context) {
      return Positioned(
        left: 24,
        right: 24,
        bottom: MediaQuery.of(context).padding.bottom + 96,
        child: IgnorePointer(
          child: Center(
            child: DecoratedBox(
              decoration: BoxDecoration(
                color: const Color(0xE6262630),
                borderRadius: BorderRadius.circular(10),
              ),
              child: Padding(
                padding: const EdgeInsets.symmetric(
                  horizontal: 16,
                  vertical: 10,
                ),
                child: Text(
                  text,
                  textAlign: TextAlign.center,
                  style: const TextStyle(
                    fontSize: 14,
                    height: 1.4,
                    color: Colors.white,
                  ),
                ),
              ),
            ),
          ),
        ),
      );
    },
  );

  overlay.insert(entry);
  Timer(const Duration(milliseconds: 1800), () {
    if (entry.mounted) entry.remove();
  });
}

/// 供自定义弹出面板使用的毛玻璃背景（iOS 风格，其他平台回落到半透明黑）。
BoxDecoration ledgerBarrierDecoration(BuildContext context) {
  final bool isIOS = Theme.of(context).platform == TargetPlatform.iOS;
  return BoxDecoration(
    color: Colors.black.withValues(alpha: isIOS ? 0.18 : 0.32),
  );
}

/// 毛玻璃容器：iOS 上使用背景模糊，避免弹出面板与页面内容糊在一起。
class LedgerBlurPanel extends StatelessWidget {
  const LedgerBlurPanel({
    super.key,
    required this.child,
    this.padding = EdgeInsets.zero,
    this.borderRadius = BorderRadius.zero,
  });

  final Widget child;
  final EdgeInsets padding;
  final BorderRadius borderRadius;

  @override
  Widget build(BuildContext context) {
    final bool isIOS = Theme.of(context).platform == TargetPlatform.iOS;
    return ClipRRect(
      borderRadius: borderRadius,
      child: BackdropFilter(
        filter: ImageFilter.blur(
          sigmaX: isIOS ? 20 : 0,
          sigmaY: isIOS ? 20 : 0,
        ),
        child: ColoredBox(
          color: Colors.white,
          child: Padding(padding: padding, child: child),
        ),
      ),
    );
  }
}
