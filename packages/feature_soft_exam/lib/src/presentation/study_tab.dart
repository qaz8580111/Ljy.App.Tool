import 'package:app_core/app_core.dart';
import 'package:app_ui/app_ui.dart';
import 'package:business_api/business_api.dart';
import 'package:material_ui/material_ui.dart';

import '../data/models/soft_exam_models.dart';
import 'widgets/se_mode_tile.dart';
import 'widgets/se_subject_banner.dart';
import 'widgets/se_subject_switcher.dart';

/// 学习 tab：当前科目下的知识点入口（随机 / 章节）。
///
/// 科目由宿主首页统一选择并持久化，这里只展示入口，不再重复选择科目；
/// 导航栏右侧可随时切换科目，切换后知识点入口立即作用于新科目。
class StudyTab extends StatelessWidget {
  const StudyTab({
    super.key,
    required this.subject,
    required this.subjects,
    required this.onSubjectChanged,
  });

  final SeSubject subject;
  final List<SeSubject> subjects;
  final ValueChanged<SeSubject> onSubjectChanged;

  @override
  Widget build(BuildContext context) {
    final RouteService router = ServiceLocator.instance.locate<RouteService>();
    return AppPage(
      title: '学习',
      actions: <Widget>[
        SeSubjectSwitcher(
          subject: subject,
          subjects: subjects,
          onSelected: onSubjectChanged,
        ),
      ],
      child: ListView(
        padding: const EdgeInsets.fromLTRB(16, 12, 16, 28),
        children: <Widget>[
          SeSubjectBanner(
            subjectName: subject.subjectName,
            description: '随机翻阅或按章节查看知识点，随时可切换科目',
            icon: Icons.school_outlined,
          ),
          const SizedBox(height: 16),
          const SectionHeader(title: '学习方式'),
          const SizedBox(height: 8),
          SeLinkTile(
            icon: Icons.shuffle_rounded,
            title: '随机知识点',
            subtitle: '从全部知识点中随机抽取，支持上一条 / 下一条',
            onTap: () => router.push(
              AppRoutes.softExamKnowledge(
                subjectCode: subject.subjectCode,
                subjectName: subject.subjectName,
              ),
            ),
          ),
          SeLinkTile(
            icon: Icons.list_alt_rounded,
            title: '章节知识点',
            subtitle: '按章节浏览，选中章节后随机翻阅该章节知识点',
            onTap: () => router.push(
              AppRoutes.softExamKnowledgeChapters(
                subjectCode: subject.subjectCode,
                subjectName: subject.subjectName,
              ),
            ),
          ),
        ],
      ),
    );
  }
}
