import 'package:material_ui/material_ui.dart';

import '../../utils/soft_exam_theme.dart';

/// 练习 / 考试通用进度条。
class SeProgressHeader extends StatelessWidget {
  const SeProgressHeader({
    super.key,
    required this.index,
    required this.total,
    this.title,
    this.trailing,
    this.showBar = true,
  });

  final int index;
  final int total;
  final String? title;
  final Widget? trailing;
  final bool showBar;

  @override
  Widget build(BuildContext context) {
    final int safeTotal = total <= 0 ? 1 : total;
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 8, 16, 10),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Row(
            children: <Widget>[
              if (title != null && title!.isNotEmpty)
                Expanded(
                  child: Text(
                    title!,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                      fontSize: 14,
                      fontWeight: FontWeight.w600,
                      color: SePalette.ink,
                    ),
                  ),
                )
              else
                const Spacer(),
              Text(
                '第 ${index + 1} / $total 题',
                style: const TextStyle(
                  fontSize: 13,
                  color: SePalette.subInk,
                  fontWeight: FontWeight.w500,
                ),
              ),
              if (trailing != null) ...<Widget>[
                const SizedBox(width: 8),
                trailing!,
              ],
            ],
          ),
          if (showBar) ...<Widget>[
            const SizedBox(height: 8),
            ClipRRect(
              borderRadius: BorderRadius.circular(4),
              child: LinearProgressIndicator(
                value: ((index + 1) / safeTotal).clamp(0.0, 1.0),
                minHeight: 6,
                backgroundColor: SePalette.line,
                color: SePalette.primary,
              ),
            ),
          ],
        ],
      ),
    );
  }
}
