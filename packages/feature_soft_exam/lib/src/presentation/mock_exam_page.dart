import 'package:app_core/app_core.dart';
import 'package:app_ui/app_ui.dart';
import 'package:business_api/business_api.dart';
import 'package:cupertino_ui/cupertino_ui.dart';
import 'package:material_ui/material_ui.dart';

import '../data/models/soft_exam_models.dart';
import '../data/soft_exam_session_store.dart';
import '../domain/soft_exam_repository.dart';
import '../utils/soft_exam_theme.dart';
import '../utils/soft_exam_toast.dart';
import 'mock_exam_controller.dart';
import 'widgets/se_essay_form.dart';
import 'widgets/se_progress_header.dart';
import 'widgets/se_question_view.dart';

/// 模拟考试：综合知识 75 题 → 案例分析 3 题 → 论文 1 题，全部提交后出成绩。
class MockExamPage extends StatefulWidget {
  const MockExamPage({
    super.key,
    required this.subjectCode,
    this.subjectName = '',
    this.resume = false,
  });

  final String subjectCode;
  final String subjectName;
  final bool resume;

  @override
  State<MockExamPage> createState() => _MockExamPageState();
}

class _MockExamPageState extends State<MockExamPage> {
  late final SoftExamRepository _repository;
  late final RouteService _router;
  late final SoftExamSessionStore _store;
  late MockExamController _controller;
  final ScrollController _scrollController = ScrollController();

  int? _lastIndex;
  SeExamResult? _submittedResult;

  @override
  void initState() {
    super.initState();
    _repository = ServiceLocator.instance.locate<SoftExamRepository>();
    _router = ServiceLocator.instance.locate<RouteService>();
    _store = ServiceLocator.instance.locate<SoftExamSessionStore>();
    _controller = _createController(null);
    _start();
  }

  MockExamController _createController(SeMockExamSession? session) {
    return MockExamController(
      repository: _repository,
      store: _store,
      subjectCode: widget.subjectCode,
      subjectName: widget.subjectName,
      resumeSession: session,
    )..addListener(_onControllerChanged);
  }

  Future<void> _start() async {
    if (widget.resume && _controller.resumeSession == null) {
      final String? userId = _repository.userId;
      final SeMockExamSession? session = userId == null
          ? null
          : await _store.read(userId);
      if (session != null && session.subjectCode == widget.subjectCode) {
        _controller
          ..removeListener(_onControllerChanged)
          ..dispose();
        _controller = _createController(session);
      }
    }
    await _controller.start();
  }

  @override
  void dispose() {
    _controller
      ..removeListener(_onControllerChanged)
      ..dispose();
    _scrollController.dispose();
    super.dispose();
  }

  void _onControllerChanged() {
    if (!mounted) return;
    if (_lastIndex != _controller.index) {
      _lastIndex = _controller.index;
      if (_scrollController.hasClients) _scrollController.jumpTo(0);
    }
    setState(() {});
  }

  Future<void> _goTo(int index) async {
    if (index == _controller.index) return;
    final String? error = await _controller.goToIndex(index);
    if (!mounted || error == null) return;
    seToast(context, error);
  }

  Future<void> _openAnswerSheet() async {
    final int? target = await showModalBottomSheet<int>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.white,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
      ),
      builder: (BuildContext context) => _AnswerSheet(
        total: _controller.total,
        current: _controller.index,
        isAnswered: _controller.isAnswered,
      ),
    );
    if (target == null || !mounted) return;
    await _goTo(target);
  }

  Future<void> _confirmSubmit() async {
    final int unanswered = _controller.total - _controller.answeredCount;
    final bool? confirmed = await showCupertinoDialog<bool>(
      context: context,
      builder: (BuildContext context) => CupertinoAlertDialog(
        title: const Text('确认交卷'),
        content: Text(
          unanswered > 0
              ? '还有 $unanswered 题未作答，交卷后不可修改，确定交卷吗？'
              : '交卷后不可修改，确定交卷吗？',
        ),
        actions: <Widget>[
          CupertinoDialogAction(
            onPressed: () => Navigator.of(context).pop(false),
            child: const Text('继续作答'),
          ),
          CupertinoDialogAction(
            isDestructiveAction: true,
            onPressed: () => Navigator.of(context).pop(true),
            child: const Text('交卷'),
          ),
        ],
      ),
    );
    if (confirmed != true || !mounted) return;

    final SeExamResult? result = await _controller.submitExam();
    if (!mounted) return;
    if (result == null) {
      seToast(context, _controller.submitError ?? '交卷失败，请稍后重试');
      return;
    }
    setState(() => _submittedResult = result);
    _router.push(AppRoutes.softExamExamResult(result.batchNo));
  }

  @override
  Widget build(BuildContext context) {
    final List<Widget> actions = <Widget>[
      if (_submittedResult == null && _controller.question != null)
        TextButton(
          onPressed: _controller.submitting ? null : _confirmSubmit,
          style: TextButton.styleFrom(
            foregroundColor: SePalette.primary,
            padding: const EdgeInsets.symmetric(horizontal: 8),
            minimumSize: const Size(40, 32),
          ),
          child: _controller.submitting
              ? const SizedBox(
                  width: 16,
                  height: 16,
                  child: CircularProgressIndicator(strokeWidth: 2),
                )
              : const Text(
                  '交卷',
                  style: TextStyle(fontSize: 15, fontWeight: FontWeight.w600),
                ),
        ),
    ];

    return AppPage(
      title: '模拟考试',
      actions: actions,
      child: _buildBody(),
    );
  }

  Widget _buildBody() {
    if (_submittedResult != null) return _buildSubmitted();
    if (_controller.loading) {
      return const StateView.loading(message: '正在生成考试试卷…');
    }
    if (_controller.error != null && _controller.question == null) {
      return StateView(
        type: AppStateType.error,
        title: '考试加载失败',
        message: _controller.error,
        actionLabel: '重试',
        onAction: _start,
      );
    }

    final SeQuestion? question = _controller.question;
    if (question == null) {
      return const StateView(title: '暂无考试题目', message: '请稍后重试或返回科目选择');
    }

    return Column(
      children: <Widget>[
        SeProgressHeader(
          index: _controller.index,
          total: _controller.total,
          title: _controller.sectionLabel,
          trailing: OutlinedButton(
            onPressed: _openAnswerSheet,
            style: OutlinedButton.styleFrom(
              minimumSize: const Size(0, 28),
              padding: const EdgeInsets.symmetric(horizontal: 10),
              side: const BorderSide(color: SePalette.line),
              foregroundColor: SePalette.ink,
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(8),
              ),
            ),
            child: const Text('题卡', style: TextStyle(fontSize: 12)),
          ),
        ),
        Expanded(child: _buildQuestion(question)),
        _buildBottomBar(),
      ],
    );
  }

  Widget _buildQuestion(SeQuestion question) {
    final bool isIOS = Theme.of(context).platform == TargetPlatform.iOS;
    final double keyboardInset =
        isIOS ? MediaQuery.viewInsetsOf(context).bottom : 0;

    if (question.isEssay) {
      return ListView(
        controller: _scrollController,
        padding: EdgeInsets.fromLTRB(16, 4, 16, 24 + keyboardInset),
        children: <Widget>[
          SeEssayForm(
            key: ValueKey<int>(question.id),
            repository: _repository,
            question: question,
            batchNo: _controller.batchNo,
            initialEssayId: _controller.essayId,
            onSaved: _controller.onEssaySaved,
          ),
        ],
      );
    }

    if (question.isCaseGroup) {
      return ListView(
        controller: _scrollController,
        padding: EdgeInsets.fromLTRB(16, 4, 16, 24 + keyboardInset),
        children: <Widget>[
          _SeMaterialCard(text: question.stem),
          const SizedBox(height: 16),
          for (int i = 0; i < question.children.length; i++) ...<Widget>[
            SeQuestionView(
              key: ValueKey<int>(question.children[i].id),
              question: question.children[i],
              number: i + 1,
              initialAnswer: _controller.answers[question.children[i].id],
              saveOnly: true,
              submitLabel: '保存作答',
              onSubmit: (String answer) =>
                  _controller.saveAnswer(question.children[i], answer),
            ),
            const SizedBox(height: 20),
          ],
        ],
      );
    }

    return ListView(
      controller: _scrollController,
      padding: EdgeInsets.fromLTRB(16, 4, 16, 24 + keyboardInset),
      children: <Widget>[
        SeQuestionView(
          key: ValueKey<int>(question.id),
          question: question,
          number: _controller.index + 1,
          initialAnswer: _controller.answers[question.id],
          saveOnly: true,
          submitLabel: '保存作答',
          onSubmit: (String answer) => _controller.saveAnswer(question, answer),
        ),
      ],
    );
  }

  Widget _buildBottomBar() {
    final bool isLast = _controller.index + 1 >= _controller.total;
    return Container(
      padding: const EdgeInsets.fromLTRB(16, 10, 16, 12),
      decoration: const BoxDecoration(
        color: Colors.white,
        border: Border(top: BorderSide(color: SePalette.line)),
      ),
      child: Row(
        children: <Widget>[
          Expanded(
            child: OutlinedButton(
              onPressed: _controller.index > 0 && !_controller.loadingNext
                  ? () => _goTo(_controller.index - 1)
                  : null,
              style: OutlinedButton.styleFrom(
                minimumSize: const Size.fromHeight(44),
                side: const BorderSide(color: SePalette.line),
                foregroundColor: SePalette.ink,
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(12),
                ),
              ),
              child: const Text('上一题'),
            ),
          ),
          const SizedBox(width: 12),
          Expanded(
            flex: 2,
            child: FilledButton(
              onPressed: _controller.loadingNext
                  ? null
                  : () {
                      if (isLast) {
                        _confirmSubmit();
                      } else {
                        _goTo(_controller.index + 1);
                      }
                    },
              style: FilledButton.styleFrom(
                backgroundColor: SePalette.primary,
                disabledBackgroundColor: SePalette.primary.withValues(
                  alpha: 0.35,
                ),
                minimumSize: const Size.fromHeight(44),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(12),
                ),
              ),
              child: _controller.loadingNext
                  ? const SizedBox(
                      width: 18,
                      height: 18,
                      child: CircularProgressIndicator(
                        strokeWidth: 2,
                        color: Colors.white,
                      ),
                    )
                  : Text(
                      isLast ? '交卷' : '下一题',
                      style: const TextStyle(
                        fontSize: 15,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildSubmitted() {
    final SeExamResult result = _submittedResult!;
    return ListView(
      padding: const EdgeInsets.fromLTRB(16, 24, 16, 28),
      children: <Widget>[
        AppCard(
          padding: const EdgeInsets.all(20),
          child: Column(
            children: <Widget>[
              Container(
                width: 56,
                height: 56,
                alignment: Alignment.center,
                decoration: const BoxDecoration(
                  color: SePalette.primarySoft,
                  shape: BoxShape.circle,
                ),
                child: const Icon(
                  Icons.task_alt_rounded,
                  size: 30,
                  color: SePalette.primary,
                ),
              ),
              const SizedBox(height: 12),
              const Text(
                '已交卷',
                style: TextStyle(
                  fontSize: 18,
                  fontWeight: FontWeight.w700,
                  color: SePalette.ink,
                ),
              ),
              const SizedBox(height: 6),
              Text(
                '本场考试已提交，成绩以服务端评定为准',
                style: const TextStyle(
                  fontSize: 12,
                  color: SePalette.subInk,
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: 20),
        FilledButton(
          onPressed: () =>
              _router.push(AppRoutes.softExamExamResult(result.batchNo)),
          style: FilledButton.styleFrom(
            backgroundColor: SePalette.primary,
            minimumSize: const Size.fromHeight(48),
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(12),
            ),
          ),
          child: const Text(
            '查看成绩',
            style: TextStyle(fontSize: 15, fontWeight: FontWeight.w600),
          ),
        ),
        const SizedBox(height: 10),
        OutlinedButton(
          onPressed: () => _router.pop(),
          style: OutlinedButton.styleFrom(
            minimumSize: const Size.fromHeight(48),
            side: const BorderSide(color: SePalette.line),
            foregroundColor: SePalette.ink,
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(12),
            ),
          ),
          child: const Text('返回', style: TextStyle(fontSize: 15)),
        ),
      ],
    );
  }
}

class _AnswerSheet extends StatelessWidget {
  const _AnswerSheet({
    required this.total,
    required this.current,
    required this.isAnswered,
  });

  final int total;
  final int current;
  final bool Function(int index) isAnswered;

  @override
  Widget build(BuildContext context) {
    return SafeArea(
      top: false,
      child: Padding(
        padding: const EdgeInsets.fromLTRB(20, 16, 20, 20),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: <Widget>[
            Row(
              children: <Widget>[
                const Expanded(
                  child: Text(
                    '题卡',
                    style: TextStyle(
                      fontSize: 17,
                      fontWeight: FontWeight.w600,
                      color: SePalette.ink,
                    ),
                  ),
                ),
                Text(
                  '已作答 ${List<int>.generate(total, (int i) => i).where(isAnswered).length} / $total',
                  style: const TextStyle(
                    fontSize: 12,
                    color: SePalette.subInk,
                  ),
                ),
              ],
            ),
            const SizedBox(height: 14),
            Flexible(
              child: GridView.builder(
                shrinkWrap: true,
                gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
                  crossAxisCount: 6,
                  mainAxisSpacing: 10,
                  crossAxisSpacing: 10,
                ),
                itemCount: total,
                itemBuilder: (BuildContext context, int index) {
                  final bool answered = isAnswered(index);
                  final bool isCurrent = index == current;
                  return InkWell(
                    onTap: () => Navigator.of(context).pop(index),
                    borderRadius: BorderRadius.circular(8),
                    child: Container(
                      alignment: Alignment.center,
                      decoration: BoxDecoration(
                        color: isCurrent
                            ? SePalette.primary
                            : answered
                            ? SePalette.successSoft
                            : SePalette.surface,
                        borderRadius: BorderRadius.circular(8),
                        border: Border.all(
                          color: isCurrent
                              ? SePalette.primary
                              : answered
                              ? SePalette.success
                              : SePalette.line,
                        ),
                      ),
                      child: Text(
                        '${index + 1}',
                        style: TextStyle(
                          fontSize: 13,
                          fontWeight: FontWeight.w600,
                          color: isCurrent
                              ? Colors.white
                              : answered
                              ? SePalette.success
                              : SePalette.subInk,
                        ),
                      ),
                    ),
                  );
                },
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _SeMaterialCard extends StatelessWidget {
  const _SeMaterialCard({required this.text});

  final String text;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: SePalette.surface,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: SePalette.line),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Row(
            children: const <Widget>[
              Icon(Icons.article_outlined, size: 16, color: SePalette.primary),
              SizedBox(width: 6),
              Text(
                '案例材料',
                style: TextStyle(
                  fontSize: 13,
                  fontWeight: FontWeight.w600,
                  color: SePalette.primary,
                ),
              ),
            ],
          ),
          const SizedBox(height: 10),
          Text(
            text,
            style: const TextStyle(
              fontSize: 14,
              height: 1.7,
              color: SePalette.ink,
            ),
          ),
        ],
      ),
    );
  }
}
