import 'package:app_ui/app_ui.dart';
import 'package:material_ui/material_ui.dart';

import '../../data/models/soft_exam_models.dart';
import '../../utils/soft_exam_theme.dart';

/// 科目选择列表（知识点 / 练习两个 tab 共用）。
///
/// 两个 tab 的首屏结构完全一致：顶部说明卡 + 科目卡片列表，
/// 因此收敛成一个组件，避免两处样式漂移；[introTitle] 为空时不渲染说明卡。
class SeSubjectList extends StatelessWidget {
  const SeSubjectList({
    super.key,
    required this.subjects,
    required this.onSelected,
    this.selectedCode,
    this.introTitle,
    this.introDescription,
  });

  final List<SeSubject> subjects;
  final ValueChanged<SeSubject> onSelected;
  final String? selectedCode;
  final String? introTitle;
  final String? introDescription;

  @override
  Widget build(BuildContext context) {
    return ListView(
      padding: const EdgeInsets.fromLTRB(16, 12, 16, 28),
      children: <Widget>[
        if (introTitle != null) ...<Widget>[
          _Intro(
            title: introTitle!,
            description: introDescription ?? '',
          ),
          const SizedBox(height: 16),
        ],
        const SectionHeader(title: '选择考试科目'),
        const SizedBox(height: 8),
        for (final SeSubject subject in subjects)
          _SubjectCard(
            subject: subject,
            selected: subject.subjectCode == selectedCode,
            onTap: () => onSelected(subject),
          ),
      ],
    );
  }
}

class _SubjectCard extends StatelessWidget {
  const _SubjectCard({
    required this.subject,
    required this.selected,
    required this.onTap,
  });

  final SeSubject subject;
  final bool selected;
  final VoidCallback onTap;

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
            child: const Icon(
              Icons.menu_book_rounded,
              size: 22,
              color: SePalette.primary,
            ),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[
                Text(
                  subject.subjectName,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    fontSize: 15,
                    fontWeight: FontWeight.w600,
                    color: SePalette.ink,
                  ),
                ),
                const SizedBox(height: 4),
                Text(
                  subject.questionCount > 0
                      ? '题库 ${subject.questionCount} 题'
                      : '综合知识 · 案例分析 · 论文',
                  style: const TextStyle(
                    fontSize: 12,
                    color: SePalette.subInk,
                  ),
                ),
              ],
            ),
          ),
          if (selected)
            const SeTag('上次选择', color: SePalette.primary)
          else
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

class _Intro extends StatelessWidget {
  const _Intro({required this.title, required this.description});

  final String title;
  final String description;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        gradient: const LinearGradient(
          colors: <Color>[Color(0xFF2F6BFF), Color(0xFF5B8DEF)],
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
        ),
        borderRadius: BorderRadius.circular(16),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Text(
            title,
            style: const TextStyle(
              fontSize: 18,
              fontWeight: FontWeight.w700,
              color: Colors.white,
            ),
          ),
          if (description.isNotEmpty) ...<Widget>[
            const SizedBox(height: 6),
            Text(
              description,
              style: TextStyle(
                fontSize: 13,
                height: 1.55,
                color: Colors.white.withValues(alpha: 0.88),
              ),
            ),
          ],
        ],
      ),
    );
  }
}
