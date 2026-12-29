import 'package:cupertino_ui/cupertino_ui.dart';
import 'package:material_ui/material_ui.dart';

import '../../domain/entities/live_source_option.dart';
import '../../utils/live_theme.dart';

/// 直播源下拉条：选项来自后台字典，选中后立即用对应链接抓取场次。
class SourceDropdownBar extends StatelessWidget {
  const SourceDropdownBar({
    super.key,
    required this.options,
    required this.selected,
    required this.optionsLoading,
    required this.busy,
    required this.error,
    required this.onSelected,
    required this.onRetry,
  });

  final List<LiveSourceOption> options;
  final LiveSourceOption? selected;
  final bool optionsLoading;
  final bool busy;
  final String? error;
  final ValueChanged<LiveSourceOption> onSelected;
  final VoidCallback onRetry;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.fromLTRB(12, 4, 6, 4),
      decoration: BoxDecoration(
        color: LiveColors.fieldBg,
        borderRadius: BorderRadius.circular(LiveSize.radiusField),
        border: Border.all(color: LiveColors.divider),
      ),
      child: Row(
        children: <Widget>[
          const Icon(
            Icons.live_tv_rounded,
            size: 18,
            color: LiveColors.textHint,
          ),
          const SizedBox(width: 8),
          Expanded(child: _buildField()),
          const SizedBox(width: 6),
          if (optionsLoading)
            const Padding(
              padding: EdgeInsets.symmetric(horizontal: 10),
              child: CupertinoActivityIndicator(radius: 8),
            )
          else
            IconButton(
              tooltip: '刷新直播源',
              onPressed: busy ? null : onRetry,
              visualDensity: VisualDensity.compact,
              icon: Icon(
                Icons.refresh_rounded,
                size: 20,
                color: busy ? LiveColors.textHint : LiveColors.primary,
              ),
            ),
        ],
      ),
    );
  }

  Widget _buildField() {
    if (options.isEmpty) {
      if (optionsLoading) {
        return const Text(
          '正在加载直播源…',
          style: TextStyle(fontSize: 14, color: LiveColors.textSub),
        );
      }
      return Row(
        children: <Widget>[
          Expanded(
            child: Text(
              error ?? '暂无可用直播源',
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: const TextStyle(fontSize: 13, color: LiveColors.danger),
            ),
          ),
          if (error != null)
            TextButton(
              onPressed: busy ? null : onRetry,
              style: TextButton.styleFrom(
                foregroundColor: LiveColors.primary,
                minimumSize: const Size(48, 32),
                padding: const EdgeInsets.symmetric(horizontal: 8),
              ),
              child: const Text('重试', style: TextStyle(fontSize: 13)),
            ),
        ],
      );
    }
    return DropdownButtonHideUnderline(
      child: DropdownButton<String>(
        value: selected?.url,
        isExpanded: true,
        icon: const Icon(
          Icons.expand_more_rounded,
          color: LiveColors.textSub,
        ),
        dropdownColor: LiveColors.card,
        borderRadius: BorderRadius.circular(LiveSize.radiusField),
        style: const TextStyle(
          fontSize: 14,
          fontWeight: FontWeight.w600,
          color: LiveColors.textMain,
        ),
        hint: const Text(
          '选择直播源',
          style: TextStyle(fontSize: 14, color: LiveColors.textHint),
        ),
        items: options
            .map(
              (LiveSourceOption option) => DropdownMenuItem<String>(
                value: option.url,
                child: Text(
                  option.label,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
              ),
            )
            .toList(growable: false),
        onChanged: busy || optionsLoading
            ? null
            : (String? url) {
                if (url == null || url == selected?.url) return;
                for (final LiveSourceOption option in options) {
                  if (option.url == url) {
                    onSelected(option);
                    return;
                  }
                }
              },
      ),
    );
  }
}
