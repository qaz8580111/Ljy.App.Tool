import 'package:app_core/app_core.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

class _FakeModule extends AppModule {
  _FakeModule({
    required this.id,
    this.order = 100,
    this.preload = false,
    this.failOnce = false,
  });

  final String id;
  final int order;
  final bool preload;

  bool failOnce;
  int registrationCount = 0;

  @override
  ModuleManifest get manifest => ModuleManifest(
        id: id,
        title: id,
        icon: const IconData(0xE000),
        routePrefix: '/$id',
        order: order,
        preload: preload,
      );

  @override
  Widget buildEntry(BuildContext context) => const SizedBox.shrink();

  @override
  Future<void> registerServices(ServiceLocator locator) async {
    registrationCount++;
    if (failOnce) {
      failOnce = false;
      throw StateError('模块初始化失败');
    }
  }
}

void main() {
  test('同一模块并发激活只会注册一次服务', () async {
    final _FakeModule module = _FakeModule(id: 'tools');
    final ModuleRuntime runtime = ModuleRuntime(
      ServiceLocator.instance,
      modules: <AppModule>[module],
    );

    await Future.wait<void>(<Future<void>>[
      runtime.activate(module),
      runtime.activate(module),
    ]);

    expect(module.registrationCount, 1);
    expect(runtime.isActivated('tools'), isTrue);
  });

  test('激活失败后允许重试', () async {
    final _FakeModule module = _FakeModule(id: 'reader', failOnce: true);
    final ModuleRuntime runtime = ModuleRuntime(
      ServiceLocator.instance,
      modules: <AppModule>[module],
    );

    await expectLater(runtime.activate(module), throwsStateError);
    expect(runtime.isActivated('reader'), isFalse);

    await runtime.activate(module);
    expect(runtime.isActivated('reader'), isTrue);
    expect(module.registrationCount, 2);
  });

  test('模块按 order 排序', () {
    final ModuleRuntime runtime = ModuleRuntime(
      ServiceLocator.instance,
      modules: <AppModule>[
        _FakeModule(id: 'finance', order: 30),
        _FakeModule(id: 'tools', order: 10),
        _FakeModule(id: 'game', order: 20),
      ],
    );

    expect(runtime.modules.map((AppModule m) => m.manifest.id), <String>[
      'tools',
      'game',
      'finance',
    ]);
  });

  test('重复模块 id 会被拒绝', () {
    expect(
      () => ModuleRuntime(
        ServiceLocator.instance,
        modules: <AppModule>[_FakeModule(id: 'dup'), _FakeModule(id: 'dup')],
      ),
      throwsArgumentError,
    );
  });

  test('preload 只激活声明了 preload 的模块', () async {
    final _FakeModule hot = _FakeModule(id: 'hot', preload: true);
    final _FakeModule cold = _FakeModule(id: 'cold');
    final ModuleRuntime runtime = ModuleRuntime(
      ServiceLocator.instance,
      modules: <AppModule>[hot, cold],
    );

    await runtime.preload();

    expect(runtime.isActivated('hot'), isTrue);
    expect(runtime.isActivated('cold'), isFalse);
    expect(cold.registrationCount, 0);
  });
}
