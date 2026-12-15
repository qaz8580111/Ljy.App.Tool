/// URL 驱动的导航能力。
///
/// 业务模块禁止直接持有 Navigator / GoRouter 实例，只能通过本接口按 URL 跳转，
/// 这样宿主才能统一接管深链、鉴权拦截和页面转场。
abstract interface class RouteService {
  /// 替换当前栈顶（Tab 切换、深链直达）。
  void go(String location, {Object? extra});

  /// 压栈并等待返回值。
  Future<T?> push<T extends Object?>(String location, {Object? extra});

  /// 出栈。
  void pop<T extends Object?>([T? result]);
}
