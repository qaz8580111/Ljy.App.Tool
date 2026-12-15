import 'package:get_it/get_it.dart';

/// 服务定位器：模块间唯一允许的“调用通道”入口。
///
/// 业务模块只能注册/获取**契约层**（business_api）中定义的抽象接口，
/// 禁止在这里注册或获取其他业务模块的具体实现类型。
class ServiceLocator {
  ServiceLocator._(this._getIt);

  static ServiceLocator? _instance;

  /// 全局唯一实例，由宿主在 bootstrap 阶段最先初始化。
  static ServiceLocator get instance => _instance ??= ServiceLocator._(GetIt.asNewInstance());

  final GetIt _getIt;

  void registerSingleton<T extends Object>(T instance) {
    if (_getIt.isRegistered<T>()) {
      _getIt.unregister<T>();
    }
    _getIt.registerSingleton<T>(instance);
  }

  /// 懒加载单例：只有首次 [locate] 时才执行构造函数，用于降低启动耗时。
  void registerLazySingleton<T extends Object>(T Function(ServiceLocator locator) create) {
    if (_getIt.isRegistered<T>()) {
      _getIt.unregister<T>();
    }
    _getIt.registerLazySingleton<T>(() => create(this));
  }

  /// 每次获取都创建新实例，适用于无状态服务。
  void registerFactory<T extends Object>(T Function(ServiceLocator locator) create) {
    if (_getIt.isRegistered<T>()) {
      _getIt.unregister<T>();
    }
    _getIt.registerFactory<T>(() => create(this));
  }

  T locate<T extends Object>() => _getIt<T>();

  bool isRegistered<T extends Object>() => _getIt.isRegistered<T>();

  /// 仅用于测试或退出登录等场景。
  Future<void> reset({bool dispose = true}) => _getIt.reset(dispose: dispose);
}
