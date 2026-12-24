import 'package:feature_oil/src/data/models/oil_models.dart';
import 'package:feature_oil/src/domain/oil_countdown.dart';
import 'package:feature_oil/src/utils/oil_format.dart';
import 'package:flutter_test/flutter_test.dart';

OilOverview _overview(Map<String, dynamic> json) => OilOverview.fromJson(json);

void main() {
  test('地区裁剪：省+市只展示城市名，直辖市保持原样', () {
    expect(oilDisplayRegion('浙江杭州'), '杭州');
    expect(oilDisplayRegion('广东省深圳市'), '深圳市');
    expect(oilDisplayRegion('北京'), '北京');
    expect(oilDisplayRegion('内蒙古自治区'), '内蒙古自治区');
    expect(oilDisplayRegion('杭州'), '杭州');
    expect(oilDisplayRegion('  '), '');
  });

  test('价格保留两位小数，空值显示占位', () {
    expect(oilFormatPrice(7.99), '7.99');
    expect(oilFormatPrice(8.5), '8.50');
    expect(oilFormatPrice(null), '--');
  });

  test('涨跌幅保留正负号，空值与零值处理正确', () {
    expect(oilFormatChange(-0.19), '-0.19');
    expect(oilFormatChange(0.19), '+0.19');
    expect(oilFormatChange(0), '0.00');
    expect(oilFormatChange(-0.004), '0.00');
    expect(oilFormatChange(null), '--');
  });

  test('预测方向箭头与文案', () {
    expect(oilDirectionArrow('下调'), '↓');
    expect(oilDirectionArrow('上调'), '↑');
    expect(oilDirectionArrow('搁浅'), '→');
    expect(oilDirectionArrow(''), '');
    expect(oilDirectionLabel('下调'), '下调');
    expect(oilDirectionLabel('  '), '待公布');
  });

  test('调价窗口文案优先用接口文本，缺失时按日期兜底', () {
    expect(
      oilWindowLabel(_overview(<String, dynamic>{'NextWindowDateText': '2027年1月8日'})),
      '2027年1月8日 24时',
    );
    expect(
      oilWindowLabel(_overview(<String, dynamic>{'NextWindowDate': '2027-01-08 00:00:00'})),
      '2027年1月8日 24时',
    );
    expect(oilWindowLabel(_overview(<String, dynamic>{})), '待公布');
  });

  test('趋势图按发布日期展示，不把最新记录标成第一个工作日', () {
    final OilTrendPoint dated = OilTrendPoint.fromJson(<String, dynamic>{
      'CycleDay': 1,
      'PublishDate': '2026-12-24 00:00:00',
      'Direction': '下调',
      'Price92': 7.80,
      'Price95': 8.30,
    });
    expect(oilTrendAxisLabel(dated), '12-24');
    expect(oilTrendTooltipTitle(dated), '12月24日 · 下调');

    final OilTrendPoint undated = OilTrendPoint.fromJson(<String, dynamic>{
      'CycleDay': 3,
      'Direction': '',
    });
    expect(oilTrendAxisLabel(undated), '--');
    expect(oilTrendTooltipTitle(undated), '油价预测');
  });

  test('数据日期短文本与跨天判断', () {
    expect(oilUpdateTimeText('11:44'), '11:44');
    expect(oilUpdateTimeText('  '), '--:--');
    expect(oilFormatShortDate(DateTime(2026, 12, 21, 8)), '12月21日');
    expect(oilIsSameDay(DateTime(2026, 12, 24, 8), DateTime(2026, 12, 24, 23)), isTrue);
    expect(oilIsSameDay(DateTime(2026, 12, 24), DateTime(2026, 12, 25)), isFalse);
  });

  test('倒计时按分钟向下取整拆分天 / 时 / 分', () {
    final DateTime target = DateTime(2027, 1, 9);
    final DateTime now = target.subtract(
      const Duration(days: 15, hours: 14, minutes: 32, seconds: 30),
    );
    final OilCountdown countdown = OilCountdown.fromTarget(target, now);
    expect(countdown.days, 15);
    expect(countdown.hours, 14);
    expect(countdown.minutes, 32);
    expect(countdown.expired, isFalse);
    expect(countdown.label, '15 天 14 小时 32 分');
  });

  test('到点与过点显示已到调价窗口', () {
    final DateTime target = DateTime(2027, 1, 9);
    expect(OilCountdown.fromTarget(target, target).expired, isTrue);

    final OilCountdown expired = OilCountdown.fromTarget(
      target,
      target.add(const Duration(minutes: 1)),
    );
    expect(expired.expired, isTrue);
    expect(expired.label, '调价窗口已到');
    expect(expired.days, 0);
  });
}
