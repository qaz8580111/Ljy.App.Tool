import 'package:feature_oil/src/data/models/oil_models.dart';
import 'package:feature_oil/src/data/oil_api.dart';
import 'package:feature_oil/src/data/oil_exceptions.dart';
import 'package:feature_oil/src/domain/oil_repository.dart';
import 'package:feature_oil/src/presentation/oil_controller.dart';
import 'package:flutter_test/flutter_test.dart';

class _FakeApi implements OilApi {
  _FakeApi(this._handler);

  final Future<OilOverview> Function() _handler;

  @override
  Future<OilOverview> getOverview() => _handler();
}

OilOverview _sample() => OilOverview.fromJson(<String, dynamic>{
  'Region': '浙江杭州',
  'UpdateTimeText': '11:44',
  'Price92': 7.99,
  'Price95': 8.49,
  'Unit': '元/升',
  'NextWindowDate': '2027-01-08 00:00:00',
  'NextWindowDateText': '2027年1月8日',
  'NextWindowDeadline': '2027-01-09 00:00:00',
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

void main() {
  test('load 成功后暴露概览并按截止时间计算倒计时', () async {
    DateTime now = DateTime(2026, 12, 24, 8, 0);
    final OilOverview data = _sample();
    final OilController controller = OilController(
      OilRepository(_FakeApi(() async => data)),
      clock: () => now,
    );
    addTearDown(controller.dispose);

    await controller.load();

    expect(controller.loading, isFalse);
    expect(controller.error, isNull);
    expect(controller.overview, same(data));
    // 2026-12-24 08:00 → 2027-01-09 00:00 = 15 天 16 小时。
    expect(controller.countdown!.days, 15);
    expect(controller.countdown!.hours, 16);
    expect(controller.countdown!.minutes, 0);

    // 回到前台后按最新时间立即纠偏，不等待计时器。
    now = DateTime(2026, 12, 25, 8, 0);
    controller.resumeCountdown();
    expect(controller.countdown!.days, 14);
  });

  test('load 失败时保留错误文案且无概览数据', () async {
    final OilController controller = OilController(
      OilRepository(
        _FakeApi(() async => throw const OilApiException(500, '服务暂时不可用')),
      ),
    );
    addTearDown(controller.dispose);

    await controller.load();

    expect(controller.loading, isFalse);
    expect(controller.overview, isNull);
    expect(controller.error, '服务暂时不可用');
  });

  test('刷新失败时保留旧数据并返回错误文案供 Toast 提示', () async {
    int calls = 0;
    final OilOverview data = _sample();
    final OilController controller = OilController(
      OilRepository(
        _FakeApi(() async {
          calls++;
          if (calls == 1) return data;
          throw const OilTimeoutException();
        }),
      ),
      clock: () => DateTime(2026, 12, 24, 8, 0),
    );
    addTearDown(controller.dispose);

    await controller.load();
    final String? message = await controller.refresh();

    expect(message, '请求超时，请稍后重试');
    expect(controller.overview, same(data));
    expect(controller.error, isNull);
  });

  test('刷新成功后更新概览并重置倒计时', () async {
    int calls = 0;
    final OilController controller = OilController(
      OilRepository(
        _FakeApi(() async {
          calls++;
          return OilOverview.fromJson(<String, dynamic>{
            'Region': '浙江杭州',
            'Price92': calls == 1 ? 7.99 : 7.80,
            'NextWindowDeadline': calls == 1
                ? '2027-01-09 00:00:00'
                : '2027-01-24 00:00:00',
          });
        }),
      ),
      clock: () => DateTime(2027, 1, 8, 12, 0),
    );
    addTearDown(controller.dispose);

    await controller.load();
    expect(controller.countdown!.days, 0);

    final String? message = await controller.refresh();
    expect(message, isNull);
    expect(controller.overview!.price92, 7.80);
    expect(controller.countdown!.days, 15);
  });
}
