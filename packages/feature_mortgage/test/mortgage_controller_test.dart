import 'package:feature_mortgage/src/data/models/mortgage_models.dart';
import 'package:feature_mortgage/src/data/mortgage_api.dart';
import 'package:feature_mortgage/src/domain/mortgage_repository.dart';
import 'package:feature_mortgage/src/presentation/mortgage_controller.dart';
import 'package:flutter_test/flutter_test.dart';

class _FakeApi implements MortgageApi {
  int calls = 0;
  MortgageRequest? last;

  @override
  Future<MortgageResult> calculate(MortgageRequest request) async {
    calls += 1;
    last = request;
    return MortgageResult.parse('每月还[3674.66]元');
  }
}

void main() {
  late _FakeApi api;
  late MortgageController controller;

  setUp(() {
    api = _FakeApi();
    controller = MortgageController(
      repository: MortgageRepository(api),
      now: DateTime(2026, 12, 8),
    );
  });

  tearDown(() => controller.dispose());

  test('进入页面按台账预填默认值', () {
    expect(controller.total.text, '480384.80');
    expect(controller.month.text, '264');
    expect(controller.yearPer.text, '3.2');
  });

  test('跨过 22 日 00:00 结转一期：余额减本金、期数减一', () {
    controller.refreshDefaults(now: DateTime(2026, 12, 22));
    expect(controller.total.text, '479128.81');
    expect(controller.month.text, '263');

    controller.refreshDefaults(now: DateTime(2027, 1, 22, 0, 1));
    expect(controller.total.text, '477869.47');
    expect(controller.month.text, '262');
  });

  test('用户改过的字段不被节点刷新覆盖', () {
    controller.total.text = '1000000';
    controller.refreshDefaults(now: DateTime(2026, 12, 22));

    expect(controller.total.text, '1000000');
    expect(controller.month.text, '263');
  });

  test('清空输入不发请求并提示补全', () async {
    controller.total.clear();
    controller.month.clear();
    controller.yearPer.clear();

    final String? message = await controller.submit();

    expect(message, isNull);
    expect(controller.fieldError, '请输入正确的贷款金额');
    expect(api.calls, 0);
  });

  test('年利率为 0 被客户端拦下（服务端会算成 NaN）', () async {
    controller.total.text = '1000000';
    controller.month.text = '360';
    controller.yearPer.text = '0';

    await controller.submit();

    expect(controller.fieldError, '请输入正确的年利率');
    expect(api.calls, 0);
  });

  test('超出上限的期数与利率被拦下', () async {
    controller.month.text = '601';
    await controller.submit();
    expect(controller.fieldError, '还款月数需为正整数');

    controller.month.text = '360';
    controller.yearPer.text = '24.1';
    await controller.submit();
    expect(controller.fieldError, '请输入正确的年利率');
    expect(api.calls, 0);
  });

  test('合法输入发出请求并写入结果', () async {
    controller.total.text = '713188.62';
    controller.month.text = '289';
    controller.yearPer.text = '3.55';

    final String? message = await controller.submit();

    expect(message, isNull);
    expect(api.calls, 1);
    expect(api.last!.total, 713188.62);
    expect(api.last!.month, 289);
    expect(api.last!.yearPer, 3.55);
    expect(controller.result!.monthly, 3674.66);
    expect(controller.request!.month, 289);
    expect(controller.loading, isFalse);
  });

  test('修改输入会清掉上一次的校验错误', () async {
    controller.yearPer.clear();
    await controller.submit();
    expect(controller.fieldError, isNotNull);

    controller.yearPer.text = '3.55';
    expect(controller.fieldError, isNull);
  });
}
