import 'package:app_core/app_core.dart';
import 'package:app_ui/app_ui.dart';
import 'package:business_api/business_api.dart';
import 'package:material_ui/material_ui.dart';

import '../data/models/soft_exam_models.dart';
import '../data/soft_exam_session_store.dart';
import '../domain/soft_exam_repository.dart';
import '../utils/soft_exam_error.dart';
import 'practice_tab.dart';
import 'study_tab.dart';
import 'widgets/se_mode_tile.dart';
import 'widgets/se_subject_banner.dart';
import 'widgets/se_subject_list.dart';
import 'widgets/se_subject_switcher.dart';

/// 软考首页：科目选择 + 学习 / 练习 / 工具 三个一级页面。
///
/// 科目从各 tab 中提取为全局上下文：
/// - 首次进入（本地无记录）先展示科目选择页，选完才进入 tab；
/// - 已有记录则直接沿用上次科目进入 tab；
/// - tab 导航栏右侧常驻科目切换入口，可随时换科目，三个 tab 同步生效。
class SoftExamHomePage extends StatefulWidget {
  const SoftExamHomePage({super.key});

  @override
  State<SoftExamHomePage> createState() => _SoftExamHomePageState();
}

class _SoftExamHomePageState extends State<SoftExamHomePage> {
  late final SoftExamRepository _repository;
  late final SoftExamSubjectStore _subjectStore;
  late final RouteService _router;

  bool _loading = true;
  String? _error;
  List<SeSubject> _subjects = const <SeSubject>[];

  /// 当前科目；为 null 表示本地无有效选择，需先走科目选择页。
  SeSubject? _subject;

  @override
  void initState() {
    super.initState();
    final ServiceLocator locator = ServiceLocator.instance;
    _repository = locator.locate<SoftExamRepository>();
    _subjectStore = locator.locate<SoftExamSubjectStore>();
    _router = locator.locate<RouteService>();
    _load();
  }

  Future<void> _load() async {
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final List<SeSubject> subjects = await _repository.getSubjects();
      final ({String code, String name})? saved = await _subjectStore.read();
      if (!mounted) return;
      setState(() {
        _subjects = subjects;
        // 本地记录可能对应已下架科目，需与最新列表校验后再使用。
        _subject = _resolve(subjects, saved?.code);
        _loading = false;
      });
    } on Object catch (error) {
      if (!mounted) return;
      setState(() {
        _error = seErrorText(error);
        _loading = false;
      });
    }
  }

  SeSubject? _resolve(List<SeSubject> subjects, String? code) {
    if (code == null || code.isEmpty) return null;
    for (final SeSubject subject in subjects) {
      if (subject.subjectCode == code) return subject;
    }
    return null;
  }

  Future<void> _selectSubject(SeSubject subject) async {
    setState(() => _subject = subject);
    await _subjectStore.save(
      code: subject.subjectCode,
      name: subject.subjectName,
    );
  }

  @override
  Widget build(BuildContext context) {
    if (_loading) {
      return const AppPage(
        title: '软考',
        child: StateView.loading(message: '正在加载科目…'),
      );
    }
    final String? loadError = _error;
    if (loadError != null) {
      return AppPage(
        title: '软考',
        child: StateView(
          type: AppStateType.error,
          title: '科目加载失败',
          message: loadError,
          actionLabel: '重试',
          onAction: _load,
        ),
      );
    }
    if (_subjects.isEmpty) {
      return AppPage(
        title: '软考',
        child: StateView(
          title: '暂无考试科目',
          message: '服务端尚未配置科目，请稍后再试',
          actionLabel: '刷新',
          onAction: _load,
        ),
      );
    }

    final SeSubject? subject = _subject;
    if (subject == null) {
      return AppPage(
        title: '软考',
        child: SeSubjectList(
          subjects: _subjects,
          introTitle: '选择考试科目',
          introDescription: '选择后即可进入学习与练习，\n之后随时可在右上角切换。',
          onSelected: _selectSubject,
        ),
      );
    }

    return AppTabScaffold(
      items: const <AppTabItem>[
        AppTabItem(
          label: '学习',
          icon: Icons.school_outlined,
          activeIcon: Icons.school_rounded,
        ),
        AppTabItem(
          label: '练习',
          icon: Icons.menu_book_outlined,
          activeIcon: Icons.menu_book,
        ),
        AppTabItem(
          label: '工具',
          icon: Icons.widgets_outlined,
          activeIcon: Icons.widgets_rounded,
        ),
      ],
      children: <Widget>[
        StudyTab(
          subject: subject,
          subjects: _subjects,
          onSubjectChanged: _selectSubject,
        ),
        PracticeTab(
          subject: subject,
          subjects: _subjects,
          onSubjectChanged: _selectSubject,
        ),
        _ToolsTab(
          subject: subject,
          subjects: _subjects,
          onSubjectChanged: _selectSubject,
          router: _router,
        ),
      ],
    );
  }
}

/// 工具 tab：错题本与论文记录两个回看入口。
class _ToolsTab extends StatelessWidget {
  const _ToolsTab({
    required this.subject,
    required this.subjects,
    required this.onSubjectChanged,
    required this.router,
  });

  final SeSubject subject;
  final List<SeSubject> subjects;
  final ValueChanged<SeSubject> onSubjectChanged;
  final RouteService router;

  @override
  Widget build(BuildContext context) {
    return AppPage(
      title: '工具',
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
            description: '回顾错题与论文记录，巩固薄弱知识点',
            icon: Icons.widgets_outlined,
          ),
          const SizedBox(height: 16),
          const SectionHeader(title: '学习记录'),
          const SizedBox(height: 8),
          SeLinkTile(
            icon: Icons.history_edu_outlined,
            title: '错题本',
            subtitle: '查看答错的题目，支持标记掌握与重温',
            onTap: () => router.push(
              AppRoutes.softExamWrongBook(
                subjectCode: subject.subjectCode,
                subjectName: subject.subjectName,
              ),
            ),
          ),
          SeLinkTile(
            icon: Icons.edit_note_outlined,
            title: '论文记录',
            subtitle: '查看论文草稿、已提交与已评阅内容',
            onTap: () => router.push(AppRoutes.softExamEssaysPattern),
          ),
        ],
      ),
    );
  }
}
