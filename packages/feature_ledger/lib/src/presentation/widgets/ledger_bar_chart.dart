import 'package:material_ui/material_ui.dart';

import '../../data/models/ledger_models.dart';
import '../../utils/ledger_date_utils.dart';
import '../../utils/ledger_period.dart';
import '../../utils/ledger_theme.dart';

/// 可横滑、可点选的柱状图。
///
/// 用 `Row + 手势` 实现，避免引入图表库；柱高按接口量级换算并做上限保护。
class LedgerBarChart extends StatelessWidget {
  const LedgerBarChart({
    super.key,
    required this.bars,
    required this.range,
    required this.selectedKey,
    required this.onSelect,
    this.barColor = LedgerColors.income,
  });

  final List<LedgerChartBar> bars;
  final LedgerTimeRange range;
  final String selectedKey;
  final ValueChanged<LedgerChartBar> onSelect;
  final Color barColor;

  static const double _maxBarHeight = 90;

  @override
  Widget build(BuildContext context) {
    if (bars.isEmpty) {
      return const SizedBox(
        height: 150,
        child: Center(
          child: Text(
            '暂无数据',
            style: TextStyle(fontSize: 12, color: LedgerColors.textHint),
          ),
        ),
      );
    }

    return SizedBox(
      height: 150,
      width: double.infinity,
      child: SingleChildScrollView(
        scrollDirection: Axis.horizontal,
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.end,
          children: <Widget>[
            for (final LedgerChartBar bar in bars) _bar(context, bar),
          ],
        ),
      ),
    );
  }

  Widget _bar(BuildContext context, LedgerChartBar bar) {
    final bool active = bar.key == selectedKey;
    final double height = (bar.value / range.divisor)
        .clamp(0, _maxBarHeight)
        .toDouble();

    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTap: () => onSelect(bar),
      child: Container(
        width: 50,
        margin: const EdgeInsets.only(right: 20),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.end,
          children: <Widget>[
            SizedBox(
              height: 100,
              child: Column(
                mainAxisAlignment: MainAxisAlignment.end,
                children: <Widget>[
                  Container(
                    width: 45,
                    height: height < 4 ? 4 : height,
                    decoration: BoxDecoration(
                      color: active ? LedgerColors.primary : barColor,
                      borderRadius: const BorderRadius.vertical(
                        top: Radius.circular(4),
                      ),
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 6),
            Text(
              ledgerFormatPeriodLabel(bar.key),
              textAlign: TextAlign.center,
              maxLines: 2,
              style: TextStyle(
                fontSize: 10,
                height: 1.2,
                color: active ? LedgerColors.primary : LedgerColors.textHint,
                fontWeight: active ? FontWeight.w600 : FontWeight.w400,
              ),
            ),
          ],
        ),
      ),
    );
  }
}
