import '../di/service_locator.dart';
import '../log/app_logger.dart';
import 'app_module.dart';
import 'module_manifest.dart';

class _ActivationState {
  Future<void>? future;

  bool isCompleted = false;
}

/// 模块运行时：管理模块的注册、懒激活与生命周期。
///
/// iOS 不允许热更新 Dart 代码，因此“按需加载”在架构上落实为：
/// 1. 模块元信息（路由/Tab）在启动期即可用，深链不会失效；
/// 2. 模块服务与页面在首次导航时才构建（[activate] 幂等、可重试）；
/// 3. 真正的动态下发交给小程序容器（iOS 禁止 Dart 热更新）。
class ModuleRuntime {
  ModuleRuntime(
    this._locator, {
    required List<AppModule> modules,
  }) : modules = List<AppModule>.unmodifiable(
          List<AppModule>.of(modules)..sort(
              (a, b) => a.manifest.order.compareTo(b.manifest.order),
            ),
        ) {
    for (final module in this.modules) {
      final ModuleManifest manifest = module.manifest;
      final String id = manifest.id;
      if (_byId.containsKey(id)) {
        throw ArgumentError('模块 id 重复注册: $id');
      }
      final String prefix = manifest.routePrefix;
      if (!prefix.startsWith('/')) {
        throw ArgumentError('模块 $id 的 routePrefix 必须以 / 开头: $prefix');
      }
      if (prefix != '/' && prefix.endsWith('/')) {
        throw ArgumentError('模块 $id 的 routePrefix 不能以 / 结尾: $prefix');
      }
      _byId[id] = module;
    }
  }

  final List<AppModule> modules;

  final ServiceLocator _locator;

  final Map<String, AppModule> _byId = <String, AppModule>{};
  final Map<String, _ActivationState> _states = <String, _ActivationState>{};

  AppModule? find(String id) => _byId[id];

  bool isActivated(String id) => _states[id]?.isCompleted ?? false;

  /// 幂等激活；失败后会重置状态，允许 [ModuleGate] 重试。
  Future<void> activate(AppModule module) {
    final state = _states.putIfAbsent(module.manifest.id, _ActivationState.new);
    return state.future ??= _activate(module, state);
  }

  Future<void> _activate(AppModule module, _ActivationState state) async {
    final id = module.manifest.id;
    try {
      _logger?.info('激活模块', tag: 'ModuleRuntime:$id');
      await module.registerServices(_locator);
      await module.onActivated();
      state.isCompleted = true;
    } catch (error, stackTrace) {
      state.future = null;
      state.isCompleted = false;
      _logger?.error('模块激活失败', tag: 'ModuleRuntime:$id', error: error, stackTrace: stackTrace);
      rethrow;
    }
  }

  /// 启动期预加载：只处理显式声明 preload 的模块，失败不阻塞启动。
  Future<void> preload() async {
    for (final module in modules.where((module) => module.manifest.preload)) {
      try {
        await activate(module);
      } catch (_) {
        // 已记录日志，运行期进入模块时会再次尝试激活。
      }
    }
  }

  Future<void> dispose() async {
    for (final module in modules) {
      await module.dispose();
    }
  }

  AppLogger? get _logger =>
      _locator.isRegistered<AppLogger>() ? _locator.locate<AppLogger>() : null;
}
