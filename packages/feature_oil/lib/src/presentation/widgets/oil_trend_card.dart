import 'package:app_ui/app_ui.dart';
import 'package:material_ui/material_ui.dart';

import '../../data/models/oil_models.dart';
import '../../utils/oil_theme.dart';
import 'oil_trend_chart.dart';

/// 趋势卡：最近 10 个工作日预估油价折线图（92 号 / 95 号）。
class OilTrendCard extends StatelessWidget {
  const OilTrendCard({super.key, required this.trend});

  final List<OilTrendPoint> trend;

  @override
  Widget build(BuildContext context) {
    // 92 / 95 号预估油价均缺失的点无法落到纵轴，过滤后再绘制。
    final List<OilTrendPoint> points = <OilTrendPoint>[
      for (final OilTrendPoint item in trend)
        if (item.price92 != null || item.price95 != null) item,
    ];

    return AppCard(
      padding: const EdgeInsets.fromLTRB(
        OilSpace.cardPad,
        OilSpace.cardPad,
        OilSpace.cardPad,
        12,
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Row(
            children: <Widget>[
              const Expanded(
                child: Text(
                  '近10个工作日预估油价趋势',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontSize: 15,
                    fontWeight: FontWeight.w600,
                    color: OilColors.textMain,
                  ),
                ),
              ),
              const SizedBox(width: 8),
              const _LegendItem(color: OilColors.primary, label: '92号'),
              const SizedBox(width: 8),
              const _LegendItem(color: OilColors.series95, label: '95号'),
              const SizedBox(width: 4),
              const Text(
                '(元/升)',
                style: TextStyle(fontSize: 11, color: OilColors.textSub),
              ),
            ],
          ),
          const SizedBox(height: 8),
          if (points.isEmpty)
            const SizedBox(
              height: OilSize.chartHeight,
              child: Center(
                child: Text(
                  '暂无趋势数据',
                  style: TextStyle(fontSize: 13, color: OilColors.textHint),
                ),
              ),
            )
          else
            OilTrendChart(points: points),
        ],
      ),
    );
  }
}

class _LegendItem extends StatelessWidget {
  const _LegendItem({required this.color, required this.label});

  final Color color;
  final String label;

  @override
  Widget build(BuildContext context) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: <Widget>[
        Container(
          width: 10,
          height: 3,
          decoration: BoxDecoration(
            color: color,
            borderRadius: BorderRadius.circular(2),
          ),
        ),
        const SizedBox(width: 4),
        Text(
          label,
          style: const TextStyle(fontSize: 11, color: OilColors.textSub),
        ),
      ],
    );
  }
}
