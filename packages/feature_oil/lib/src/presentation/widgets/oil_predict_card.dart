import 'package:app_ui/app_ui.dart';
import 'package:material_ui/material_ui.dart';

import '../../data/models/oil_models.dart';
import '../../utils/oil_format.dart';
import '../../utils/oil_theme.dart';

/// 本轮预测卡：预测方向 + 92 / 95 号预计调整幅度。
class OilPredictCard extends StatelessWidget {
  const OilPredictCard({super.key, required this.overview});

  final OilOverview overview;

  @override
  Widget build(BuildContext context) {
    final String direction = oilDirectionLabel(overview.direction);
    final String arrow = oilDirectionArrow(overview.direction);
    final Color color = oilDirectionColor(overview.direction);

    return AppCard(
      padding: const EdgeInsets.all(OilSpace.cardPad),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Row(
            children: <Widget>[
              const Text(
                '本轮预测',
                style: TextStyle(
                  fontSize: 15,
                  fontWeight: FontWeight.w600,
                  color: OilColors.textMain,
                ),
              ),
              const SizedBox(width: 10),
              Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: 10,
                  vertical: 4,
                ),
                decoration: BoxDecoration(
                  color: color.withValues(alpha: 0.10),
                  borderRadius: BorderRadius.circular(20),
                ),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: <Widget>[
                    if (arrow.isNotEmpty) ...<Widget>[
                      Text(
                        arrow,
                        style: TextStyle(
                          fontSize: 14,
                          fontWeight: FontWeight.w700,
                          color: color,
                          height: 1.1,
                        ),
                      ),
                      const SizedBox(width: 4),
                    ],
                    Text(
                      direction,
                      style: TextStyle(
                        fontSize: 13,
                        fontWeight: FontWeight.w600,
                        color: color,
                        height: 1.2,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 16),
          Row(
            crossAxisAlignment: CrossAxisAlignment.end,
            children: <Widget>[
              Expanded(
                child: _ChangeBlock(
                  label: '92号',
                  value: oilFormatChange(overview.change92),
                  color: color,
                ),
              ),
              const SizedBox(width: 16),
              Expanded(
                child: _ChangeBlock(
                  label: '95号',
                  value: oilFormatChange(overview.change95),
                  color: color,
                ),
              ),
              Padding(
                padding: const EdgeInsets.only(bottom: 4),
                child: Text(
                  overview.displayUnit,
                  style: const TextStyle(
                    fontSize: 12,
                    color: OilColors.textSub,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 14),
          const Text(
            '（最终以发改委公告为准）',
            style: TextStyle(fontSize: 11, color: OilColors.textHint),
          ),
        ],
      ),
    );
  }
}

class _ChangeBlock extends StatelessWidget {
  const _ChangeBlock({
    required this.label,
    required this.value,
    required this.color,
  });

  final String label;
  final String value;
  final Color color;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: <Widget>[
        Text(
          label,
          style: const TextStyle(
            fontSize: 12,
            color: OilColors.textSub,
            height: 1.2,
          ),
        ),
        const SizedBox(height: 4),
        Text(
          value,
          style: TextStyle(
            fontSize: 22,
            fontWeight: FontWeight.w700,
            color: color,
            height: 1.2,
            fontFeatures: const <FontFeature>[FontFeature.tabularFigures()],
          ),
        ),
      ],
    );
  }
}
