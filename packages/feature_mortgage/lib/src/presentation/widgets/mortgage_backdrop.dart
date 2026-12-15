import 'package:material_ui/material_ui.dart';

import '../../utils/mortgage_theme.dart';

/// 顶部渐变背景：底部大圆角 + 两枚柔光圆，营造悬浮层次。
class MortgageBackdrop extends StatelessWidget {
  const MortgageBackdrop({super.key, this.height = 260});

  final double height;

  @override
  Widget build(BuildContext context) {
    return IgnorePointer(
      child: SizedBox(
        height: height,
        width: double.infinity,
        child: ClipRRect(
          borderRadius: const BorderRadius.vertical(
            bottom: Radius.circular(MortgageSize.headerBottomRadius),
          ),
          child: DecoratedBox(
            decoration: const BoxDecoration(
              gradient: MortgageColors.headerGradient,
            ),
            child: Stack(
              children: <Widget>[
                Positioned(
                  top: -60,
                  right: -40,
                  child: _Glow(size: 190, opacity: 0.14),
                ),
                Positioned(
                  top: 88,
                  left: -64,
                  child: _Glow(size: 150, opacity: 0.10),
                ),
                Positioned(
                  bottom: -18,
                  right: 26,
                  child: Icon(
                    Icons.home_rounded,
                    size: 96,
                    color: Colors.white.withValues(alpha: 0.10),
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

class _Glow extends StatelessWidget {
  const _Glow({required this.size, required this.opacity});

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
