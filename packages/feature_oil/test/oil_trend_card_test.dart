import 'package:feature_oil/src/data/models/oil_models.dart';
import 'package:feature_oil/src/presentation/widgets/oil_trend_card.dart';
import 'package:feature_oil/src/presentation/widgets/oil_trend_chart.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

void main() {
  testWidgets('新接口 Trend 的 Price92 / Price95 能正常渲染趋势图', (
    WidgetTester tester,
  ) async {
    // 与线上 /api/AppOil/GetOverview 当前返回保持一致。
    final OilOverview overview = OilOverview.fromJson(<String, dynamic>{
      'Region': '浙江杭州',
      'PriceDate': '2026-12-24 00:00:00',
      'UpdateTimeText': '11:44',
      'Price92': 7.99,
      'Price95': 8.49,
      'Unit': '元/升',
      'NextWindowDate': '2026-12-24 00:00:00',
      'NextWindowDateText': '2026年12月24日',
      'NextWindowDeadline': '2026-12-25 00:00:00',
      'Direction': '下调',
      'Change92': -0.19,
      'Change95': -0.19,
      'Trend': <Map<String, dynamic>>[
        <String, dynamic>{
          'CycleDay': 1,
          'PublishDate': '2026-12-24 00:00:00',
          'Direction': '下调',
          'Price92': 7.80,
          'Price95': 8.30,
        },
      ],
    });

    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: SingleChildScrollView(
            child: OilTrendCard(trend: overview.trend),
          ),
        ),
      ),
    );

    expect(find.byType(OilTrendChart), findsOneWidget);
    expect(find.text('暂无趋势数据'), findsNothing);
    // 默认不选中任何日期，说明块只在点击 / 拖动后出现。
    expect(find.text('12月24日 · 下调'), findsNothing);

    await tester.tap(find.byType(OilTrendChart));
    await tester.pump();
    expect(find.text('12月24日 · 下调'), findsOneWidget);
    expect(find.text('7.80'), findsOneWidget);
    expect(find.text('8.30'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });
}
