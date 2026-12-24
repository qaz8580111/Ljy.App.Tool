import 'models/oil_models.dart';

/// 油价数据源契约；演示层只依赖该接口，便于替换实现与测试注入。
abstract interface class OilApi {
  /// 获取油价首页概览（匿名接口，无需登录态）。
  Future<OilOverview> getOverview();
}
