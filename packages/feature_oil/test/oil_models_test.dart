import 'package:feature_oil/src/data/models/oil_models.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('解析概览接口完整响应', () {
    final OilOverview overview = OilOverview.fromJson(<String, dynamic>{
      'Region': '浙江杭州',
      'PriceDate': '2026-12-24 00:00:00',
      'UpdateTimeText': '11:44',
      'Price92': 7.99,
      'Price95': 8.49,
      'Unit': '元/升',
      'NextWindowDate': '2027-01-08 00:00:00',
      'NextWindowDateText': '2027年1月8日',
      'NextWindowDeadline': '2027-01-09 00:00:00',
      'RemainingDays': 15,
      'RemainingHours': 10,
      'RemainingMinutes': 8,
      'Direction': '下调',
      'Change92': -0.19,
      'Change95': -0.19,
      'Trend': <Map<String, dynamic>>[
        <String, dynamic>{
          'CycleDay': 2,
          'PublishDate': '2026-12-25 00:00:00',
          'Direction': '下调',
          'Price92': 7.81,
          'Price95': 8.31,
        },
        <String, dynamic>{
          'CycleDay': 1,
          'PublishDate': '2026-12-24 00:00:00',
          'Direction': '下调',
          'Price92': 7.80,
          'Price95': 8.30,
        },
      ],
    });

    expect(overview.region, '浙江杭州');
    expect(overview.priceDate, DateTime(2026, 12, 24));
    expect(overview.updateTimeText, '11:44');
    expect(overview.price92, 7.99);
    expect(overview.price95, 8.49);
    expect(overview.displayUnit, '元/升');
    expect(overview.nextWindowDate, DateTime(2027, 1, 8));
    expect(overview.nextWindowDateText, '2027年1月8日');
    expect(overview.countdownTarget, DateTime(2027, 1, 9));
    expect(overview.direction, '下调');
    expect(overview.change92, -0.19);
    expect(overview.change95, -0.19);
    expect(overview.trend.length, 2);
    expect(overview.trend.first.cycleDay, 1);
    expect(overview.trend.last.cycleDay, 2);
    expect(overview.trend.first.price92, 7.80);
    expect(overview.trend.first.price95, 8.30);
    expect(overview.trend.last.price92, 7.81);
  });

  test('可空字段缺失时安全回落', () {
    final OilOverview overview = OilOverview.fromJson(<String, dynamic>{
      'Region': '浙江杭州',
      'Price92': null,
      'Price95': null,
      'Unit': '',
      'NextWindowDate': '2027-01-08 00:00:00',
      'NextWindowDateText': '',
      'NextWindowDeadline': null,
      'Direction': '搁浅',
      'Trend': null,
    });

    expect(overview.price92, isNull);
    expect(overview.price95, isNull);
    expect(overview.priceDate, isNull);
    expect(overview.displayUnit, '元/升');
    expect(overview.trend, isEmpty);
    // Deadline 缺失时按窗口日次日 00:00 兜底。
    expect(overview.countdownTarget, DateTime(2027, 1, 9));
  });

  test('趋势按 CycleDay 升序并保留最新 10 条', () {
    final List<Map<String, dynamic>> trend = <Map<String, dynamic>>[
      for (int day = 11; day >= 1; day--)
        <String, dynamic>{'CycleDay': day, 'Price92': 7.80},
    ];
    final OilOverview overview = OilOverview.fromJson(<String, dynamic>{
      'Region': '浙江杭州',
      'Trend': trend,
    });

    expect(overview.trend.length, 10);
    expect(overview.trend.first.cycleDay, 2);
    expect(overview.trend.last.cycleDay, 11);
  });

  test('趋势按发布日期升序，日期缺失时回落到 CycleDay', () {
    final OilOverview overview = OilOverview.fromJson(<String, dynamic>{
      'Region': '浙江杭州',
      'Trend': <Map<String, dynamic>>[
        <String, dynamic>{
          'CycleDay': 1,
          'PublishDate': '2026-12-25 00:00:00',
          'Price92': 7.81,
        },
        <String, dynamic>{
          'CycleDay': 2,
          'PublishDate': '2026-12-24 00:00:00',
          'Price92': 7.80,
        },
      ],
    });

    expect(overview.trend.first.publishDate, DateTime(2026, 12, 24));
    expect(overview.trend.last.publishDate, DateTime(2026, 12, 25));
  });

  test('字符串数字与 T 分隔时间可宽松解析', () {
    final OilOverview overview = OilOverview.fromJson(<String, dynamic>{
      'Region': '浙江杭州',
      'Price92': '7.99',
      'Price95': '8.49',
      'NextWindowDeadline': '2027-01-09T00:00:00',
      'Change92': '-0.19',
      'Trend': <Map<String, dynamic>>[
        <String, dynamic>{
          'CycleDay': '1',
          'Price92': '7.80',
          'Price95': '8.30',
        },
      ],
    });

    expect(overview.price92, 7.99);
    expect(overview.price95, 8.49);
    expect(overview.change92, -0.19);
    expect(overview.nextWindowDeadline, DateTime(2027, 1, 9));
    expect(overview.trend.single.cycleDay, 1);
    expect(overview.trend.single.price92, 7.80);
    expect(overview.trend.single.price95, 8.30);
  });
}
