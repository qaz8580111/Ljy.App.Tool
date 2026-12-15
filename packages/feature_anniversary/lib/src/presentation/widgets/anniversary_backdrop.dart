import 'package:material_ui/material_ui.dart';

import '../../utils/anniversary_theme.dart';

/// 顶部渐变背景：底部圆角 + 半透明装饰圆，卡片悬浮其上。
class AnniversaryBackdrop extends StatelessWidget {
  const AnniversaryBackdrop({super.key});

  @override
  Widget build(BuildContext context) {
    return IgnorePointer(
      child: SizedBox(
        height: AnniversarySize.gradientH,
        width: double.infinity,
        child: ClipRRect(
          borderRadius: const BorderRadius.vertical(
            bottom: Radius.circular(30),
          ),
          child: DecoratedBox(
            decoration: const BoxDecoration(
              gradient: AnniversaryColors.headerGradient,
            ),
            child: Stack(
              children: <Widget>[
                Positioned(
                  top: -46,
                  right: -34,
                  child: _GlowCircle(size: 168, opacity: 0.16),
                ),
                Positioned(
                  top: 92,
                  left: -56,
                  child: _GlowCircle(size: 148, opacity: 0.12),
                ),
                Positioned(
                  top: 22,
                  right: 72,
                  child: _GlowCircle(size: 26, opacity: 0.24),
                ),
                Positioned(
                  bottom: 18,
                  right: 34,
                  child: Icon(
                    Icons.favorite_rounded,
                    size: 74,
                    color: Colors.white.withValues(alpha: 0.14),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _GlowCircle extends StatelessWidget {
  const _GlowCircle({required this.size, required this.opacity});

  final double size;
  final double opacity;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: size,
      height: size,
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        color: Colors.white.withValues(alpha: opacity),
      ),
    );
  }
}
