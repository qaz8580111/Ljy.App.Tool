import 'package:material_ui/material_ui.dart';

import '../../utils/soft_exam_theme.dart';

/// 各 tab 顶部的科目横幅卡片：展示当前科目与一句功能说明。
///
/// 学习 / 练习 / 工具三个 tab 首屏结构统一为「横幅 + 分组标题 + 内容」，
/// 仅 [icon] 与 [description] 随 tab 语义变化，保证切换 tab 时视觉连贯。
class SeSubjectBanner extends StatelessWidget {
  const SeSubjectBanner({
    super.key,
    required this.subjectName,
    required this.description,
    required this.icon,
  });

  final String subjectName;
  final String description;
  final IconData icon;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: SePalette.primarySoft,
        borderRadius: BorderRadius.circular(16),
      ),
      child: Row(
        children: <Widget>[
          Icon(icon, size: 28, color: SePalette.primary),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[
                Text(
                  subjectName,
                  style: const TextStyle(
                    fontSize: 16,
                    fontWeight: FontWeight.w700,
                    color: SePalette.ink,
                  ),
                ),
                const SizedBox(height: 4),
                Text(
                  description,
                  style: const TextStyle(
                    fontSize: 12,
                    color: SePalette.subInk,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
