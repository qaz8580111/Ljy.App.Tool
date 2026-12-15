import 'package:app_core/app_core.dart';
import 'package:app_ui/app_ui.dart';
import 'package:business_api/business_api.dart';
import 'package:flutter/widgets.dart';

class NotFoundPage extends StatelessWidget {
  const NotFoundPage({super.key, required this.location});

  final String location;

  @override
  Widget build(BuildContext context) {
    return AppPage(
      title: '页面不存在',
      child: StateView(
        type: AppStateType.error,
        title: '无法打开页面',
        message: location,
        actionLabel: '回到工作台',
        onAction: () =>
            ServiceLocator.instance.locate<RouteService>().go(AppRoutes.workspace),
      ),
    );
  }
}
