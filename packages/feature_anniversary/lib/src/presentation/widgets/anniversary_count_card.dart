import 'package:material_ui/material_ui.dart';

import '../../domain/anniversary_countdown.dart';
import '../../utils/anniversary_theme.dart';

/// 生日 / 相恋倒计时小卡：图标胶囊 + 天数 + 时分秒。
class AnniversaryCountCard extends StatelessWidget {
  const AnniversaryCountCard({
    super.key,
    required this.title,
    required this.icon,
    required this.iconGradient,
    required this.countdown,
    required this.todayText,
  });

  final String title;
  final IconData icon;
  final Gradient iconGradient;
  final AnniversaryCountdown countdown;

  /// 当天文案（`isToday` 为 true 时展示）。
  final String todayText;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      label: '$title，${countdown.isToday ? todayText : countdown.text}',
      child: Container(
        padding: const EdgeInsets.fromLTRB(14, 16, 14, 16),
        decoration: BoxDecoration(
          color: AnniversaryColors.card,
          borderRadius: BorderRadius.circular(AnniversarySize.radiusSmall),
          boxShadow: AnniversaryShadows.card,
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: <Widget>[
            Row(
              children: <Widget>[
                Container(
                  width: 30,
                  height: 30,
                  decoration: BoxDecoration(
                    gradient: iconGradient,
                    borderRadius: BorderRadius.circular(10),
                    boxShadow: AnniversaryShadows.chip,
                  ),
                  child: Icon(icon, size: 17, color: Colors.white),
                ),
                const SizedBox(width: 8),
                Text(
                  title,
                  style: const TextStyle(
                    fontSize: 15,
                    fontWeight: FontWeight.w600,
                    color: AnniversaryColors.textMain,
                  ),
                ),
              ],
            ),
            const SizedBox(height: 14),
            if (countdown.isToday)
              Text(
                todayText,
                maxLines: 3,
                style: const TextStyle(
                  fontSize: 13,
                  height: 1.45,
                  fontWeight: FontWeight.w500,
                  color: AnniversaryColors.accentDeep,
                ),
              )
            else ...<Widget>[
              Row(
                crossAxisAlignment: CrossAxisAlignment.baseline,
                textBaseline: TextBaseline.alphabetic,
                children: <Widget>[
                  Text(
                    '${countdown.days}',
                    style: const TextStyle(
                      fontSize: 26,
                      height: 1.0,
                      fontWeight: FontWeight.w700,
                      color: AnniversaryColors.accentDeep,
                      fontFeatures: <FontFeature>[FontFeature.tabularFigures()],
                    ),
                  ),
                  const SizedBox(width: 2),
                  const Text(
                    '天',
                    style: TextStyle(
                      fontSize: 12,
                      fontWeight: FontWeight.w500,
                      color: AnniversaryColors.textSub,
                    ),
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      countdown.clock,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        fontSize: 12,
                        height: 1.2,
                        color: AnniversaryColors.textSub,
                        fontFeatures: <FontFeature>[
                          FontFeature.tabularFigures(),
                        ],
                      ),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 8),
              const Text(
                '距离下一次',
                style: TextStyle(
                  fontSize: 11,
                  color: AnniversaryColors.textHint,
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }
}
