import 'dart:async';

/// 跨模块领域事件的基类。
///
/// 具体事件定义在契约层（business_api），模块之间只通过事件类型通信，
/// 不持有对方的类型引用。
abstract class AppEvent {
  const AppEvent();
}

/// 轻量级进程内事件总线（同步广播）。
///
/// 适用于“阅读模块埋点 -> 宿主/记账模块感知”这类弱耦合通知；
/// 不适用于强一致的数据流，强一致场景请使用接口调用。
class AppEventBus {
  final StreamController<AppEvent> _controller =
      StreamController<AppEvent>.broadcast(sync: true);

  Stream<T> on<T extends AppEvent>() =>
      _controller.stream.where((event) => event is T).cast<T>();

  void emit(AppEvent event) {
    if (!_controller.isClosed) {
      _controller.add(event);
    }
  }

  Future<void> dispose() => _controller.close();
}
