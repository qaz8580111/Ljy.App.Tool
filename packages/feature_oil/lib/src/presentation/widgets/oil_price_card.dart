import 'package:material_ui/material_ui.dart';

import '../../data/models/oil_models.dart';
import '../../utils/oil_format.dart';
import '../../utils/oil_theme.dart';

/// 今日油价主卡：渐变头部 + 92 / 95 号价格。
class OilPriceCard extends StatelessWidget {
  const OilPriceCard({super.key, required this.overview, required this.today});

  final OilOverview overview;

  /// 页面当前时间，用于判断 `PriceDate` 是否为当天。
  final DateTime today;

  @override
  Widget build(BuildContext context) {
    final String region = oilDisplayRegion(overview.region);
    final String title = region.isEmpty ? '今日油价' : '$region 今日油价';
    final DateTime? priceDate = overview.priceDate;
    final bool showDataDate =
        priceDate != null && !oilIsSameDay(priceDate, today);

    return Container(
      padding: const EdgeInsets.all(OilSpace.cardPad),
      decoration: BoxDecoration(
        gradient: OilColors.headerGradient,
        borderRadius: BorderRadius.circular(OilSize.radiusCard),
        boxShadow: OilShadows.hero,
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Row(
            crossAxisAlignment: CrossAxisAlignment.baseline,
            textBaseline: TextBaseline.alphabetic,
            children: <Widget>[
              Expanded(
                child: Text(
                  title,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    color: Colors.white,
                    fontSize: 18,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ),
              const SizedBox(width: 8),
              Text(
                '更新于 ${oilUpdateTimeText(overview.updateTimeText)}',
                style: TextStyle(
                  color: Colors.white.withValues(alpha: 0.82),
                  fontSize: 12,
                ),
              ),
            ],
          ),
          const SizedBox(height: 18),
          Row(
            crossAxisAlignment: CrossAxisAlignment.end,
            children: <Widget>[
              Expanded(
                child: _PriceBlock(
                  label: '92号',
                  value: oilFormatPrice(overview.price92),
                ),
              ),
              Container(
                width: 1,
                height: 44,
                margin: const EdgeInsets.symmetric(horizontal: 14),
                color: Colors.white.withValues(alpha: 0.22),
              ),
              Expanded(
                child: _PriceBlock(
                  label: '95号',
                  value: oilFormatPrice(overview.price95),
                ),
              ),
              const SizedBox(width: 8),
              Padding(
                padding: const EdgeInsets.only(bottom: 4),
                child: Text(
                  overview.displayUnit,
                  style: TextStyle(
                    color: Colors.white.withValues(alpha: 0.78),
                    fontSize: 12,
                  ),
                ),
              ),
            ],
          ),
          if (showDataDate) ...<Widget>[
            const SizedBox(height: 12),
            Text(
              '数据日期 ${oilFormatShortDate(priceDate)} · 当天暂无报价',
              style: TextStyle(
                color: Colors.white.withValues(alpha: 0.72),
                fontSize: 11,
              ),
            ),
          ],
        ],
      ),
    );
  }
}

class _PriceBlock extends StatelessWidget {
  const _PriceBlock({required this.label, required this.value});

  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: <Widget>[
        Text(
          label,
          style: TextStyle(
            color: Colors.white.withValues(alpha: 0.78),
            fontSize: 12,
            height: 1.2,
          ),
        ),
        const SizedBox(height: 4),
        Text(
          value,
          style: const TextStyle(
            color: Colors.white,
            fontSize: 28,
            fontWeight: FontWeight.w700,
            height: 1.15,
            fontFeatures: <FontFeature>[FontFeature.tabularFigures()],
          ),
        ),
      ],
    );
  }
}
