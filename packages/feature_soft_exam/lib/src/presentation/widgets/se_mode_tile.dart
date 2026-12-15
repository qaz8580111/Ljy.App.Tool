import 'package:app_ui/app_ui.dart';
import 'package:material_ui/material_ui.dart';

import '../../data/models/soft_exam_enums.dart';
import '../../data/models/soft_exam_models.dart';
import '../../utils/soft_exam_theme.dart';

/// 练习模式入口卡片。
class SeModeTile extends StatelessWidget {
  const SeModeTile({
    super.key,
    required this.mode,
    required this.onTap,
    this.loading = false,
  });

  final SePracticeModeItem mode;
  final VoidCallback? onTap;
  final bool loading;

  @override
  Widget build(BuildContext context) {
    return AppCard(
      margin: const EdgeInsets.only(bottom: 10),
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 14),
      onTap: onTap,
      child: Row(
        children: <Widget>[
          Container(
            width: 44,
            height: 44,
            alignment: Alignment.center,
            decoration: BoxDecoration(
              color: SePalette.primarySoft,
              borderRadius: BorderRadius.circular(12),
            ),
            child: loading
                ? const SizedBox(
                    width: 18,
                    height: 18,
                    child: CircularProgressIndicator(strokeWidth: 2),
                  )
                : Icon(
                    seModeIcon(mode.practiceMode),
                    size: 22,
                    color: SePalette.primary,
                  ),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[
                Row(
                  children: <Widget>[
                    Expanded(
                      child: Text(
                        mode.displayName,
                        style: const TextStyle(
                          fontSize: 15,
                          fontWeight: FontWeight.w600,
                          color: SePalette.ink,
                        ),
                      ),
                    ),
                    if (mode.defaultQuestionCount > 0)
                      SeTag(
                        '${mode.defaultQuestionCount} 题',
                        color: SePalette.subInk,
                      ),
                  ],
                ),
                if (mode.description.isNotEmpty) ...<Widget>[
                  const SizedBox(height: 4),
                  Text(
                    mode.description,
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                      fontSize: 12,
                      height: 1.45,
                      color: SePalette.subInk,
                    ),
                  ),
                ],
              ],
            ),
          ),
          const SizedBox(width: 6),
          const Icon(
            Icons.chevron_right_rounded,
            size: 20,
            color: SePalette.subInk,
          ),
        ],
      ),
    );
  }
}

/// 学习工具入口（错题本 / 论文记录）。
class SeLinkTile extends StatelessWidget {
  const SeLinkTile({
    super.key,
    required this.icon,
    required this.title,
    required this.subtitle,
    required this.onTap,
    this.margin = const EdgeInsets.only(bottom: 10),
  });

  final IconData icon;
  final String title;
  final String subtitle;
  final VoidCallback onTap;
  final EdgeInsetsGeometry margin;

  @override
  Widget build(BuildContext context) {
    return AppCard(
      margin: margin,
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 14),
      onTap: onTap,
      child: Row(
        children: <Widget>[
          Container(
            width: 40,
            height: 40,
            alignment: Alignment.center,
            decoration: BoxDecoration(
              color: SePalette.surface,
              borderRadius: BorderRadius.circular(10),
            ),
            child: Icon(icon, size: 20, color: SePalette.subInk),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[
                Text(
                  title,
                  style: const TextStyle(
                    fontSize: 14,
                    fontWeight: FontWeight.w600,
                    color: SePalette.ink,
                  ),
                ),
                const SizedBox(height: 2),
                Text(
                  subtitle,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    fontSize: 12,
                    color: SePalette.subInk,
                  ),
                ),
              ],
            ),
          ),
          const Icon(
            Icons.chevron_right_rounded,
            size: 20,
            color: SePalette.subInk,
          ),
        ],
      ),
    );
  }
}

IconData seModeIcon(int mode) => switch (mode) {
  SePracticeMode.comprehensive => Icons.menu_book_outlined,
  SePracticeMode.caseAnalysis => Icons.assignment_outlined,
  SePracticeMode.essay => Icons.edit_note_rounded,
  SePracticeMode.module => Icons.category_outlined,
  SePracticeMode.mockExam => Icons.timer_outlined,
  SePracticeMode.wrongReview => Icons.history_edu_outlined,
  _ => Icons.school_outlined,
};
