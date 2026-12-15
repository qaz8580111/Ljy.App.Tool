import 'package:cupertino_ui/cupertino_ui.dart';
import 'package:material_ui/material_ui.dart';

enum AppStateType { loading, empty, error }

class StateView extends StatelessWidget {
  const StateView({
    super.key,
    this.type = AppStateType.empty,
    this.title,
    this.message,
    this.actionLabel,
    this.onAction,
  });

  const StateView.loading({super.key, this.message})
      : type = AppStateType.loading,
        title = null,
        actionLabel = null,
        onAction = null;

  final AppStateType type;
  final String? title;
  final String? message;
  final String? actionLabel;
  final VoidCallback? onAction;

  @override
  Widget build(BuildContext context) {
    if (type == AppStateType.loading) {
      return Center(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: <Widget>[
            const CupertinoActivityIndicator(radius: 14),
            if (message != null) ...<Widget>[
              const SizedBox(height: 14),
              Text(
                message!,
                style: Theme.of(context).textTheme.bodySmall,
              ),
            ],
          ],
        ),
      );
    }

    final isError = type == AppStateType.error;
    return Center(
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 32),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: <Widget>[
            Icon(
              isError ? CupertinoIcons.exclamationmark_circle : CupertinoIcons.tray,
              size: 44,
              color: const Color(0xFFB0B0B8),
            ),
            const SizedBox(height: 14),
            Text(
              title ?? (isError ? '加载失败' : '暂无内容'),
              style: Theme.of(context).textTheme.titleMedium,
              textAlign: TextAlign.center,
            ),
            if (message != null) ...<Widget>[
              const SizedBox(height: 6),
              Text(
                message!,
                style: Theme.of(context).textTheme.bodySmall,
                textAlign: TextAlign.center,
              ),
            ],
            if (actionLabel != null && onAction != null) ...<Widget>[
              const SizedBox(height: 20),
              SizedBox(
                width: 140,
                child: FilledButton(
                  onPressed: onAction,
                  child: Text(actionLabel!),
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }
}
