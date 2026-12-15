import 'package:material_ui/material_ui.dart';

import '../../utils/ledger_theme.dart';

/// 分类 / 记账图标：支持网络图与相对路径，加载失败或为空时回落灰色占位。
class LedgerIcon extends StatelessWidget {
  const LedgerIcon({
    super.key,
    required this.url,
    this.size = 32,
    this.radius = 8,
  });

  final String url;
  final double size;
  final double radius;

  @override
  Widget build(BuildContext context) {
    final BorderRadius borderRadius = BorderRadius.circular(radius);
    if (url.trim().isEmpty) return _fallback(borderRadius);

    return ClipRRect(
      borderRadius: borderRadius,
      child: Image.network(
        url,
        width: size,
        height: size,
        fit: BoxFit.cover,
        errorBuilder: (BuildContext context, Object error, StackTrace? stack) =>
            _fallback(borderRadius),
      ),
    );
  }

  Widget _fallback(BorderRadius borderRadius) {
    return Container(
      width: size,
      height: size,
      decoration: BoxDecoration(
        color: const Color(0xFFF0F0F0),
        borderRadius: borderRadius,
      ),
      child: Icon(
        Icons.category_outlined,
        size: size * 0.45,
        color: const Color(0xFFBBBBBB),
      ),
    );
  }
}

/// iOS 风格分割线。
class LedgerDivider extends StatelessWidget {
  const LedgerDivider({super.key, this.height = 0.5, this.color});

  final double height;
  final Color? color;

  @override
  Widget build(BuildContext context) {
    return Container(height: height, color: color ?? LedgerColors.divider);
  }
}
