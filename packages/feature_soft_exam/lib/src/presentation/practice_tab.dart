import 'package:app_core/app_core.dart';
import 'package:app_ui/app_ui.dart';
import 'package:business_api/business_api.dart';
import 'package:cupertino_ui/cupertino_ui.dart';
import 'package:material_ui/material_ui.dart';

import '../data/models/soft_exam_enums.dart';
import '../data/models/soft_exam_models.dart';
import '../data/soft_exam_session_store.dart';
import '../domain/soft_exam_repository.dart';
import '../utils/soft_exam_error.dart';
import '../utils/soft_exam_theme.dart';
import '../utils/soft_exam_toast.dart';
import 'widgets/se_mode_tile.dart';
import 'widgets/se_subject_banner.dart';
import 'widgets/se_subject_switcher.dart';

/// 练习 tab：当前科目下的六种练习模式。
///
/// 科目由宿主首页统一选择并持久化；模式接口失败时回落到本地默认六项，
/// 保证离线也能进入各练习流程。
class PracticeTab extends StatefulWidget {
  const PracticeTab({
    super.key,
    required this.subject,
    required this.subjects,
    required this.onSubjectChanged,
  });

  final SeSubject subject;
  final List<SeSubject> subjects;
  final ValueChanged<SeSubject> onSubjectChanged;

  @override
  State<PracticeTab> createState() => _PracticeTabState();
}

class _PracticeTabState extends State<PracticeTab> {
  late final SoftExamRepository _repository;
  late final SoftExamSessionStore _store;
  late final RouteService _router;

  bool _loading = true;
  String? _error;
  List<SePracticeModeItem> _modes = const <SePracticeModeItem>[];

  static const List<SePracticeModeItem> _fallbackModes = <SePracticeModeItem>[
    SePracticeModeItem(
      practiceMode: SePracticeMode.comprehensive,
      modeName: '综合知识',
      description: '随机抽取综合知识客观题，逐题判分并展示解析',
      defaultQuestionCount: 20,
    ),
    SePracticeModeItem(
      practiceMode: SePracticeMode.caseAnalysis,
      modeName: '案例分析',
      description: '按案例大题逐题作答，提交后即时判分',
      defaultQuestionCount: 3,
    ),
    SePracticeModeItem(
      practiceMode: SePracticeMode.essay,
      modeName: '论文',
      description: '一次一道论文题，保存后可继续修改',
      defaultQuestionCount: 1,
    ),
    SePracticeModeItem(
      practiceMode: SePracticeMode.module,
      modeName: '模块练习',
      description: '按知识模块随机抽题，集中突破薄弱环节',
      defaultQuestionCount: 10,
    ),
    SePracticeModeItem(
      practiceMode: SePracticeMode.mockExam,
      modeName: '模拟考试',
      description: '综合知识 75 题、案例 3 题、论文 1 题，全部提交后出成绩',
      defaultQuestionCount: 79,
    ),
    SePracticeModeItem(
      practiceMode: SePracticeMode.wrongReview,
      modeName: '重温错题',
      description: '从错题本随机抽题，答对后自动标记为已掌握',
      defaultQuestionCount: 10,
    ),
  ];

  @override
  void initState() {
    super.initState();
    _repository = ServiceLocator.instance.locate<SoftExamRepository>();
    _store = ServiceLocator.instance.locate<SoftExamSessionStore>();
    _router = ServiceLocator.instance.locate<RouteService>();
    _load();
  }

  Future<void> _load() async {
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final List<SePracticeModeItem> modes = await _repository.getPracticeModes();
      if (!mounted) return;
      final List<SePracticeModeItem> valid = modes
          .where((SePracticeModeItem item) {
            return SePracticeMode.isValid(item.practiceMode);
          })
          .toList();
      setState(() {
        _modes = valid.isEmpty ? _fallbackModes : valid;
        _loading = false;
      });
    } on Object catch (error) {
      if (!mounted) return;
      setState(() {
        _modes = _fallbackModes;
        _error = seErrorText(error);
        _loading = false;
      });
    }
  }

  bool _requireLogin() {
    if (_repository.isLoggedIn) return true;
    seToast(context, '请先登录后再开始练习');
    return false;
  }

  Future<void> _onModeTap(SePracticeModeItem mode) async {
    if (!_requireLogin()) return;
    switch (mode.practiceMode) {
      case SePracticeMode.essay:
        _router.push(
          AppRoutes.softExamEssayPractice(
            subjectCode: widget.subject.subjectCode,
            subjectName: widget.subject.subjectName,
          ),
        );
      case SePracticeMode.mockExam:
        await _openMockExam();
      case SePracticeMode.module:
        await _pickModule(mode);
      default:
        _openPractice(mode);
    }
  }

  void _openPractice(SePracticeModeItem mode, {String? moduleCode}) {
    _router.push(
      AppRoutes.softExamPractice(
        subjectCode: widget.subject.subjectCode,
        subjectName: widget.subject.subjectName,
        mode: mode.practiceMode,
        moduleCode: moduleCode,
        count: mode.defaultQuestionCount,
      ),
    );
  }

  Future<void> _pickModule(SePracticeModeItem mode) async {
    final SeModule? module = await showModalBottomSheet<SeModule>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.white,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
      ),
      builder: (BuildContext context) => _ModulePickerSheet(
        repository: _repository,
        subjectCode: widget.subject.subjectCode,
      ),
    );
    if (module == null || !mounted) return;
    _openPractice(mode, moduleCode: module.moduleCode);
  }

  Future<void> _openMockExam() async {
    final String? userId = _repository.userId;
    final SeMockExamSession? session = userId == null
        ? null
        : await _store.read(userId);
    if (!mounted) return;

    final String subjectCode = widget.subject.subjectCode;
    if (session != null && session.subjectCode == subjectCode) {
      final _MockResumeChoice? choice =
          await showCupertinoDialog<_MockResumeChoice>(
            context: context,
            builder: (BuildContext context) => CupertinoAlertDialog(
              title: const Text('发现未完成的模拟考试'),
              content: Text(
                '上次进行到第 ${session.index + 1} / ${session.total} 题，是否继续？',
              ),
              actions: <Widget>[
                CupertinoDialogAction(
                  onPressed: () => Navigator.of(context).pop(),
                  child: const Text('取消'),
                ),
                CupertinoDialogAction(
                  onPressed: () =>
                      Navigator.of(context).pop(_MockResumeChoice.restart),
                  child: const Text('重新开始'),
                ),
                CupertinoDialogAction(
                  isDefaultAction: true,
                  onPressed: () =>
                      Navigator.of(context).pop(_MockResumeChoice.resume),
                  child: const Text('继续考试'),
                ),
              ],
            ),
          );
      if (choice == null || !mounted) return;
      if (choice == _MockResumeChoice.restart) {
        await _store.clear();
      }
      _router.push(
        AppRoutes.softExamMockExam(
          subjectCode: subjectCode,
          subjectName: widget.subject.subjectName,
          resume: choice == _MockResumeChoice.resume,
        ),
      );
      return;
    }

    _router.push(
      AppRoutes.softExamMockExam(
        subjectCode: subjectCode,
        subjectName: widget.subject.subjectName,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return AppPage(
      title: '练习',
      actions: <Widget>[
        SeSubjectSwitcher(
          subject: widget.subject,
          subjects: widget.subjects,
          onSelected: widget.onSubjectChanged,
        ),
      ],
      child: _buildBody(),
    );
  }

  Widget _buildBody() {
    if (_loading) {
      return const StateView.loading(message: '正在加载练习模式…');
    }

    return ListView(
      padding: const EdgeInsets.fromLTRB(16, 12, 16, 28),
      children: <Widget>[
        SeSubjectBanner(
          subjectName: widget.subject.subjectName,
          description: '选择练习模式开始作答，答错自动进入错题本',
          icon: Icons.workspace_premium_outlined,
        ),
        const SizedBox(height: 16),
        const SectionHeader(title: '练习模式'),
        const SizedBox(height: 8),
        for (final SePracticeModeItem mode in _modes)
          SeModeTile(mode: mode, onTap: () => _onModeTap(mode)),
        if (_error != null) ...<Widget>[
          const SizedBox(height: 4),
          Row(
            children: <Widget>[
              const Icon(
                Icons.info_outline,
                size: 14,
                color: SePalette.subInk,
              ),
              const SizedBox(width: 6),
              const Expanded(
                child: Text(
                  '练习模式获取失败，已使用默认配置',
                  style: TextStyle(fontSize: 12, color: SePalette.subInk),
                ),
              ),
              TextButton(onPressed: _load, child: const Text('重试')),
            ],
          ),
        ],
      ],
    );
  }
}

enum _MockResumeChoice { resume, restart }

/// 模块选择弹层：进入时懒加载当前科目的知识模块。
class _ModulePickerSheet extends StatefulWidget {
  const _ModulePickerSheet({
    required this.repository,
    required this.subjectCode,
  });

  final SoftExamRepository repository;
  final String subjectCode;

  @override
  State<_ModulePickerSheet> createState() => _ModulePickerSheetState();
}

class _ModulePickerSheetState extends State<_ModulePickerSheet> {
  bool _loading = true;
  String? _error;
  List<SeModule> _modules = const <SeModule>[];

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final List<SeModule> modules = await widget.repository.getModules(
        widget.subjectCode,
      );
      if (!mounted) return;
      setState(() {
        _modules = modules;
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

  @override
  Widget build(BuildContext context) {
    return SafeArea(
      top: false,
      child: SizedBox(
        height: MediaQuery.sizeOf(context).height * 0.7,
        child: Column(
          children: <Widget>[
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 16, 12, 8),
              child: Row(
                children: <Widget>[
                  const Expanded(
                    child: Text(
                      '选择知识模块',
                      style: TextStyle(
                        fontSize: 17,
                        fontWeight: FontWeight.w600,
                        color: SePalette.ink,
                      ),
                    ),
                  ),
                  IconButton(
                    onPressed: () => Navigator.of(context).pop(),
                    icon: const Icon(
                      Icons.close_rounded,
                      color: SePalette.subInk,
                    ),
                  ),
                ],
              ),
            ),
            Expanded(child: _buildBody()),
          ],
        ),
      ),
    );
  }

  Widget _buildBody() {
    if (_loading) return const StateView.loading(message: '正在加载模块…');
    final String? loadError = _error;
    if (loadError != null) {
      return StateView(
        type: AppStateType.error,
        title: '模块加载失败',
        message: loadError,
        actionLabel: '重试',
        onAction: _load,
      );
    }
    if (_modules.isEmpty) {
      return const StateView(title: '暂无知识模块', message: '请稍后再试');
    }

    return ListView.separated(
      padding: const EdgeInsets.fromLTRB(16, 4, 16, 20),
      itemCount: _modules.length,
      separatorBuilder: (BuildContext context, int index) =>
          const SizedBox(height: 10),
      itemBuilder: (BuildContext context, int index) {
        final SeModule module = _modules[index];
        return AppCard(
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 14),
          onTap: () => Navigator.of(context).pop(module),
          child: Row(
            children: <Widget>[
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: <Widget>[
                    Text(
                      module.moduleName,
                      style: const TextStyle(
                        fontSize: 15,
                        fontWeight: FontWeight.w600,
                        color: SePalette.ink,
                      ),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      module.questionCount > 0
                          ? '${module.questionCount} 题'
                          : '随机抽题',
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
      },
    );
  }
}
