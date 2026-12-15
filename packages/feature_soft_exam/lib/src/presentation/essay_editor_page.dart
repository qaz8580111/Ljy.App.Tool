import 'package:app_core/app_core.dart';
import 'package:app_ui/app_ui.dart';
import 'package:material_ui/material_ui.dart';

import '../data/models/soft_exam_enums.dart';
import '../data/models/soft_exam_models.dart';
import '../domain/soft_exam_repository.dart';
import '../utils/soft_exam_error.dart';
import '../utils/soft_exam_theme.dart';
import '../utils/soft_exam_toast.dart';
import 'widgets/se_essay_form.dart';

/// 论文练习 / 作答页：
/// - 传 [subjectCode]：按论文模式随机出一道题；
/// - 传 [essayId]：加载已保存的论文继续编辑。
class EssayEditorPage extends StatefulWidget {
  const EssayEditorPage({
    super.key,
    this.subjectCode,
    this.subjectName = '',
    this.essayId,
  }) : assert(subjectCode != null || essayId != null);

  final String? subjectCode;
  final String subjectName;
  final int? essayId;

  @override
  State<EssayEditorPage> createState() => _EssayEditorPageState();
}

class _EssayEditorPageState extends State<EssayEditorPage> {
  late final SoftExamRepository _repository;

  bool _loading = true;
  bool _busy = false;
  String? _error;
  SeQuestion? _question;
  SeEssayDetail? _essay;
  String? _batchNo;

  bool get _isPractice => widget.essayId == null;

  @override
  void initState() {
    super.initState();
    _repository = ServiceLocator.instance.locate<SoftExamRepository>();
    _load();
  }

  Future<void> _load() async {
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final int? essayId = widget.essayId;
      if (essayId != null) {
        final SeEssayDetail? essay = await _repository.getEssayDetail(essayId);
        if (!mounted) return;
        if (essay == null) {
          setState(() {
            _loading = false;
            _error = '论文不存在或无权访问';
          });
          return;
        }
        final SeQuestion? question = await _repository.getQuestionDetail(
          essay.questionId,
        );
        if (!mounted) return;
        setState(() {
          _essay = essay;
          _question = question;
          _batchNo = essay.batchNo;
          _loading = false;
          if (question == null) _error = '论文题目加载失败，仅可查看已保存内容';
        });
        return;
      }

      final SePracticeResult result = await _repository.startPractice(
        subjectCode: widget.subjectCode!,
        practiceMode: SePracticeMode.essay,
        questionCount: 1,
      );
      if (!mounted) return;
      setState(() {
        _question = result.question;
        _batchNo = result.batchNo;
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

  Future<void> _changeQuestion() async {
    if (_busy) return;
    setState(() => _busy = true);
    try {
      final SePracticeResult result = await _repository.startPractice(
        subjectCode: widget.subjectCode!,
        practiceMode: SePracticeMode.essay,
        questionCount: 1,
      );
      if (!mounted) return;
      setState(() {
        _question = result.question;
        _batchNo = result.batchNo;
        _essay = null;
      });
    } on Object catch (error) {
      if (mounted) seToast(context, seErrorText(error));
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return AppPage(
      title: _isPractice ? '论文练习' : '论文作答',
      actions: <Widget>[
        if (_isPractice)
          TextButton(
            onPressed: _busy || _loading ? null : _changeQuestion,
            style: TextButton.styleFrom(
              foregroundColor: SePalette.primary,
              padding: const EdgeInsets.symmetric(horizontal: 8),
              minimumSize: const Size(40, 32),
            ),
            child: const Text('换一题', style: TextStyle(fontSize: 15)),
          ),
      ],
      child: _buildBody(),
    );
  }

  Widget _buildBody() {
    if (_loading) return const StateView.loading(message: '正在准备论文题目…');

    final SeQuestion? question = _question;
    if (question == null) {
      return StateView(
        type: AppStateType.error,
        title: '题目加载失败',
        message: _error ?? '暂无可用的论文题目',
        actionLabel: _isPractice ? '重新出题' : '重试',
        onAction: _isPractice ? _changeQuestion : _load,
      );
    }

    final bool isIOS = Theme.of(context).platform == TargetPlatform.iOS;
    final double keyboardInset =
        isIOS ? MediaQuery.viewInsetsOf(context).bottom : 0;

    return ListView(
      padding: EdgeInsets.fromLTRB(16, 12, 16, 24 + keyboardInset),
      children: <Widget>[
        if (_error != null) ...<Widget>[
          Container(
            margin: const EdgeInsets.only(bottom: 12),
            padding: const EdgeInsets.all(12),
            decoration: BoxDecoration(
              color: SePalette.warningSoft,
              borderRadius: BorderRadius.circular(10),
            ),
            child: Text(
              _error!,
              style: const TextStyle(fontSize: 12, color: SePalette.warning),
            ),
          ),
        ],
        SeEssayForm(
          key: ValueKey<int>(question.id),
          repository: _repository,
          question: question,
          batchNo: _batchNo,
          initialEssay: _essay,
          initialEssayId: _essay == null ? widget.essayId : null,
        ),
      ],
    );
  }
}
