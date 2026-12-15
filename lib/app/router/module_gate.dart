import 'package:app_core/app_core.dart';
import 'package:app_ui/app_ui.dart';
import 'package:flutter/widgets.dart';

/// 模块懒激活门禁：
/// 首次进入模块时才执行 registerServices / onActivated，
/// 加载失败可原地重试，不影响其他业务模块。
class ModuleGate extends StatefulWidget {
  const ModuleGate({
    super.key,
    required this.module,
    required this.runtime,
    required this.builder,
  });

  final AppModule module;
  final ModuleRuntime runtime;
  final WidgetBuilder builder;

  @override
  State<ModuleGate> createState() => _ModuleGateState();
}

class _ModuleGateState extends State<ModuleGate> {
  late Future<void> _activation;

  @override
  void initState() {
    super.initState();
    _activation = widget.runtime.activate(widget.module);
  }

  void _retry() {
    setState(() {
      _activation = widget.runtime.activate(widget.module);
    });
  }

  @override
  Widget build(BuildContext context) {
    if (widget.runtime.isActivated(widget.module.manifest.id)) {
      return widget.builder(context);
    }

    return FutureBuilder<void>(
      future: _activation,
      builder: (BuildContext context, AsyncSnapshot<void> snapshot) {
        if (snapshot.connectionState != ConnectionState.done) {
          return AppPage(
            title: widget.module.manifest.title,
            child: StateView.loading(
              message: '正在加载${widget.module.manifest.title}…',
            ),
          );
        }
        if (snapshot.hasError) {
          return AppPage(
            title: widget.module.manifest.title,
            child: StateView(
              type: AppStateType.error,
              title: '模块加载失败',
              message: '${snapshot.error}',
              actionLabel: '重试',
              onAction: _retry,
            ),
          );
        }
        return widget.builder(context);
      },
    );
  }
}
