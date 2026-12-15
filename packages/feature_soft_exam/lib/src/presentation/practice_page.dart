import 'package:app_core/app_core.dart';
import 'package:app_ui/app_ui.dart';
import 'package:material_ui/material_ui.dart';

import '../data/models/soft_exam_enums.dart';
import '../data/models/soft_exam_models.dart';
import '../domain/soft_exam_repository.dart';
import '../utils/soft_exam_format.dart';
import '../utils/soft_exam_theme.dart';
import '../utils/soft_exam_toast.dart';
import 'practice_controller.dart';
import 'widgets/se_progress_header.dart';
import 'widgets/se_question_view.dart';

/// 一题一结果的练习页：综合知识、案例分析、模块练习与重温错题。
class PracticePage extends StatefulWidget {
  const PracticePage({
    super.key,
    required this.subjectCode,
    required this.subjectName,
    required this.practiceMode,
    this.moduleCode,
    this.questionCount,
  });

  final String subjectCode;
  final String subjectName;
  final int practiceMode;
  final String? moduleCode;
  final int? questionCount;

  @override
  State<PracticePage> createState() => _PracticePageState();
}

class _PracticePageState extends State<PracticePage> {
  late final SoftExamRepository _repository;
  late final RouteService _router;
  late final PracticeController _controller;
  final ScrollController _scrollController = ScrollController();

  int? _lastIndex;

  @override
  void initState() {
    super.initState();
    _repository = ServiceLocator.instance.locate<SoftExamRepository>();
    _router = ServiceLocator.instance.locate<RouteService>();
    _controller = PracticeController(
      repository: _repository,
      subjectCode: widget.subjectCode,
      practiceMode: widget.practiceMode,
      moduleCode: widget.moduleCode,
      questionCount: widget.questionCount,
    )..addListener(_onControllerChanged);
    _controller.start();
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
      if (_scrollController.hasClients) {
        _scrollController.jumpTo(0);
      }
    }
    setState(() {});
  }

  Future<void> _next() async {
    final String? error = await _controller.next();
    if (!mounted || error == null) return;
    seToast(context, error);
  }

  Future<void> _restart() async {
    _lastIndex = null;
    await _controller.start();
    if (_scrollController.hasClients) _scrollController.jumpTo(0);
  }

  @override
  Widget build(BuildContext context) {
    return AppPage(
      title: SePracticeMode.label(widget.practiceMode),
      child: _buildBody(),
    );
  }

  Widget _buildBody() {
    if (_controller.loading) {
      return const StateView.loading(message: '正在生成练习…');
    }
    if (_controller.error != null && _controller.paper == null) {
      return StateView(
        type: AppStateType.error,
        title: '练习加载失败',
        message: _controller.error,
        actionLabel: '重试',
        onAction: _restart,
      );
    }
    if (_controller.finished) {
      return _buildSummary();
    }

    final SeQuestion? question = _controller.question;
    if (question == null) {
      return StateView(
        title: '暂无可用题目',
        message: '当前条件下没有可练习的题目，请更换模块或稍后再试',
        actionLabel: '返回',
        onAction: () => _router.pop(),
      );
    }

    return Column(
      children: <Widget>[
        SeProgressHeader(
          index: _controller.index,
          total: _controller.total,
          title: _headerTitle,
          showBar: true,
        ),
        Expanded(child: _buildQuestion(question)),
        _buildBottomBar(),
      ],
    );
  }

  String get _headerTitle {
    if (widget.subjectName.isEmpty) {
      return SePracticeMode.label(widget.practiceMode);
    }
    return widget.subjectName;
  }

  Widget _buildQuestion(SeQuestion question) {
    final bool isIOS = Theme.of(context).platform == TargetPlatform.iOS;
    final double keyboardInset =
        isIOS ? MediaQuery.viewInsetsOf(context).bottom : 0;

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
              onSubmit: (String answer) =>
                  _controller.submit(question.children[i], answer),
              result: _controller.results[question.children[i].id],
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
          onSubmit: (String answer) => _controller.submit(question, answer),
          result: _controller.results[question.id],
        ),
      ],
    );
  }

  Widget _buildBottomBar() {
    final bool isLast = _controller.index + 1 >= _controller.total;
    final bool enabled = _controller.canGoNext && !_controller.loadingNext;

    return Container(
      padding: const EdgeInsets.fromLTRB(16, 10, 16, 12),
      decoration: const BoxDecoration(
        color: Colors.white,
        border: Border(top: BorderSide(color: SePalette.line)),
      ),
      child: Row(
        children: <Widget>[
          Expanded(
            child: Text(
              _controller.currentAnswered
                  ? (isLast ? '已完成本组全部题目' : '本题已作答，可继续下一题')
                  : '请完成本题作答',
              style: const TextStyle(fontSize: 12, color: SePalette.subInk),
            ),
          ),
          const SizedBox(width: 12),
          SizedBox(
            width: 132,
            child: FilledButton(
              onPressed: enabled ? _next : null,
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
                      isLast ? '完成练习' : '下一题',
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

  Widget _buildSummary() {
    return ListView(
      padding: const EdgeInsets.fromLTRB(16, 20, 16, 28),
      children: <Widget>[
        Container(
          padding: const EdgeInsets.all(20),
          decoration: BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.circular(16),
          ),
          child: Column(
            children: <Widget>[
              Container(
                width: 56,
                height: 56,
                alignment: Alignment.center,
                decoration: const BoxDecoration(
                  color: SePalette.successSoft,
                  shape: BoxShape.circle,
                ),
                child: const Icon(
                  Icons.check_rounded,
                  size: 30,
                  color: SePalette.success,
                ),
              ),
              const SizedBox(height: 12),
              const Text(
                '练习完成',
                style: TextStyle(
                  fontSize: 18,
                  fontWeight: FontWeight.w700,
                  color: SePalette.ink,
                ),
              ),
              const SizedBox(height: 6),
              Text(
                '${widget.subjectName.isEmpty ? SePracticeMode.label(widget.practiceMode) : widget.subjectName} · '
                '${SePracticeMode.label(widget.practiceMode)}',
                style: const TextStyle(fontSize: 12, color: SePalette.subInk),
              ),
            ],
          ),
        ),
        const SizedBox(height: 14),
        AppCard(
          padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 16),
          child: Row(
            children: <Widget>[
              _SummaryCell(
                label: '答对',
                value: '${_controller.correctCount}',
                color: SePalette.success,
              ),
              _SummaryCell(
                label: '答错',
                value: '${_controller.wrongCount}',
                color: SePalette.danger,
              ),
              _SummaryCell(
                label: '已作答',
                value: '${_controller.answeredCount}',
                color: SePalette.primary,
              ),
              _SummaryCell(
                label: '得分',
                value:
                    '${seFormatScore(_controller.earnedScore)}/${seFormatScore(_controller.maxScore)}',
                color: SePalette.ink,
              ),
            ],
          ),
        ),
        const SizedBox(height: 20),
        FilledButton(
          onPressed: _restart,
          style: FilledButton.styleFrom(
            backgroundColor: SePalette.primary,
            minimumSize: const Size.fromHeight(48),
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(12),
            ),
          ),
          child: const Text(
            '再练一组',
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

class _SummaryCell extends StatelessWidget {
  const _SummaryCell({
    required this.label,
    required this.value,
    required this.color,
  });

  final String label;
  final String value;
  final Color color;

  @override
  Widget build(BuildContext context) {
    return Expanded(
      child: Column(
        children: <Widget>[
          Text(
            value,
            style: TextStyle(
              fontSize: 18,
              fontWeight: FontWeight.w700,
              color: color,
            ),
          ),
          const SizedBox(height: 4),
          Text(
            label,
            style: const TextStyle(fontSize: 12, color: SePalette.subInk),
          ),
        ],
      ),
    );
  }
}

/// 案例分析的材料区，与小题编号统一风格。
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
            children: <Widget>[
              const Icon(
                Icons.article_outlined,
                size: 16,
                color: SePalette.primary,
              ),
              const SizedBox(width: 6),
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
