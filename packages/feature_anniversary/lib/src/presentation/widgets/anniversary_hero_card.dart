import 'package:material_ui/material_ui.dart';

import '../../data/anniversary_config.dart';
import '../../utils/anniversary_theme.dart';

/// 在一起天数主卡：渐变数字 + 起始日徽标 + 心跳水印。
class AnniversaryHeroCard extends StatelessWidget {
  const AnniversaryHeroCard({super.key, required this.days});

  final int days;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.fromLTRB(
        AnniversarySpace.cardPadH,
        AnniversarySpace.cardPadV,
        AnniversarySpace.cardPadH,
        18,
      ),
      decoration: BoxDecoration(
        color: AnniversaryColors.card,
        borderRadius: BorderRadius.circular(AnniversarySize.radiusMain),
        boxShadow: AnniversaryShadows.card,
      ),
      child: Stack(
        children: <Widget>[
          // 右上角淡淡的心形水印，增加层次但不干扰数字。
          Positioned(
            top: -26,
            right: -18,
            child: Icon(
              Icons.favorite_rounded,
              size: 112,
              color: AnniversaryColors.accent.withValues(alpha: 0.06),
            ),
          ),
          Column(
            children: <Widget>[
              Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: <Widget>[
                  Icon(
                    Icons.favorite_rounded,
                    size: 13,
                    color: AnniversaryColors.accent,
                  ),
                  const SizedBox(width: 6),
                  const Text(
                    '在一起的时光',
                    style: TextStyle(
                      fontSize: 13,
                      letterSpacing: 1.4,
                      color: AnniversaryColors.textHint,
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 10),
              SizedBox(
                height: 72,
                child: FittedBox(
                  fit: BoxFit.scaleDown,
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.baseline,
                    textBaseline: TextBaseline.alphabetic,
                    children: <Widget>[
                      ShaderMask(
                        blendMode: BlendMode.srcIn,
                        shaderCallback: (Rect bounds) => AnniversaryColors
                            .headerGradient
                            .createShader(bounds),
                        child: Text(
                          '$days',
                          style: const TextStyle(
                            fontSize: 64,
                            height: 1.0,
                            fontWeight: FontWeight.w800,
                            color: Colors.white,
                          ),
                        ),
                      ),
                      const SizedBox(width: 6),
                      const Text(
                        '天',
                        style: TextStyle(
                          fontSize: 18,
                          fontWeight: FontWeight.w600,
                          color: AnniversaryColors.textMain,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
              const SizedBox(height: 14),
              Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: 12,
                  vertical: 6,
                ),
                decoration: BoxDecoration(
                  color: AnniversaryColors.accent.withValues(alpha: 0.08),
                  borderRadius: BorderRadius.circular(999),
                ),
                child: const Text(
                  '自 ${AnniversaryConfig.startDateText} 起',
                  style: TextStyle(
                    fontSize: 12,
                    fontWeight: FontWeight.w500,
                    color: AnniversaryColors.accentDeep,
                  ),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}
