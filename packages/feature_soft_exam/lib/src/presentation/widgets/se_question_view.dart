import 'package:material_ui/material_ui.dart';

import '../../data/models/soft_exam_enums.dart';
import '../../data/models/soft_exam_models.dart';
import '../../data/soft_exam_json.dart';
import '../../utils/soft_exam_format.dart';
import '../../utils/soft_exam_theme.dart';
import '../../utils/soft_exam_toast.dart';
import 'se_result_panel.dart';

/// 统一题目视图：题干 + 标签 + 作答区 + 判分结果。
///
/// - 练习模式：传入 [result] 后自动锁定并展示解析；
/// - 模拟考试：`saveOnly = true`，只保存答案，不展示对错。
class SeQuestionView extends StatefulWidget {
  const SeQuestionView({
    super.key,
    required this.question,
    required this.onSubmit,
    this.result,
    this.initialAnswer,
    this.onChanged,
    this.submitLabel,
    this.enabled = true,
    this.showSubmit = true,
    this.saveOnly = false,
    this.showHeader = true,
    this.number,
  });

  final SeQuestion question;
  final SeSubmitAnswerResult? result;
  final String? initialAnswer;
  final ValueChanged<String>? onChanged;
  final Future<String?> Function(String answer) onSubmit;
  final String? submitLabel;
  final bool enabled;
  final bool showSubmit;
  final bool saveOnly;
  final bool showHeader;
  final int? number;

  @override
  State<SeQuestionView> createState() => _SeQuestionViewState();
}

class _SeQuestionViewState extends State<SeQuestionView> {
  final Set<String> _selected = <String>{};
  late final TextEditingController _textController;
  bool _submitting = false;
  bool _saved = false;

  SeQuestion get _question => widget.question;
  bool get _locked => widget.result != null || !widget.enabled;
  bool get _isChoice => SeQuestionType.isChoice(_question.questionType);
  bool get _isMulti => _question.questionType == SeQuestionType.multiChoice;

  @override
  void initState() {
    super.initState();
    _textController = TextEditingController(text: widget.initialAnswer ?? '');
    if (_isChoice) {
      _selected.addAll(seOptionSet(widget.initialAnswer));
    }
  }

  @override
  void didUpdateWidget(covariant SeQuestionView oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.question.id != widget.question.id) {
      _selected
        ..clear()
        ..addAll(seOptionSet(widget.initialAnswer));
      _textController.text = widget.initialAnswer ?? '';
      _saved = false;
    }
  }

  @override
  void dispose() {
    _textController.dispose();
    super.dispose();
  }

  String get _answerText {
    if (_isChoice) {
      final List<String> values = _selected.toList()..sort();
      return values.join();
    }
    return _textController.text.trim();
  }

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: <Widget>[
        if (widget.showHeader) ...<Widget>[
          _buildTags(),
          const SizedBox(height: 10),
        ],
        Text(
          widget.number == null
              ? _question.stem
              : '${widget.number}. ${_question.stem}',
          style: const TextStyle(
            fontSize: 16,
            height: 1.65,
            fontWeight: FontWeight.w500,
            color: SePalette.ink,
          ),
        ),
        if (_question.questionType == SeQuestionType.multiChoice) ...<Widget>[
          const SizedBox(height: 6),
          const Text(
            '多选题，可选择多个选项',
            style: TextStyle(fontSize: 12, color: SePalette.subInk),
          ),
        ],
        if (_question.questionType == SeQuestionType.essay) ...<Widget>[
          const SizedBox(height: 12),
          const Text(
            '论文题请在下方论文编辑区完成作答。',
            style: TextStyle(fontSize: 13, color: SePalette.subInk),
          ),
        ] else ...<Widget>[
          const SizedBox(height: 14),
          if (_isChoice)
            _buildOptions()
          else
            _buildTextInput(),
          const SizedBox(height: 16),
          if (widget.result != null)
            SeResultPanel(result: widget.result!)
          else ...<Widget>[
            if (_saved) ...<Widget>[
              Row(
                children: <Widget>[
                  const Icon(
                    Icons.check_circle_outline,
                    size: 16,
                    color: SePalette.success,
                  ),
                  const SizedBox(width: 6),
                  Text(
                    widget.saveOnly ? '已保存，可继续修改' : '已提交',
                    style: const TextStyle(
                      fontSize: 13,
                      color: SePalette.success,
                      fontWeight: FontWeight.w500,
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 10),
            ],
            if (widget.showSubmit && widget.enabled)
              SizedBox(
                width: double.infinity,
                child: FilledButton(
                  onPressed: _submitting ? null : _submit,
                  style: FilledButton.styleFrom(
                    backgroundColor: SePalette.primary,
                    disabledBackgroundColor: SePalette.primary.withValues(
                      alpha: 0.4,
                    ),
                    minimumSize: const Size.fromHeight(46),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(12),
                    ),
                  ),
                  child: _submitting
                      ? const SizedBox(
                          width: 18,
                          height: 18,
                          child: CircularProgressIndicator(
                            strokeWidth: 2,
                            color: Colors.white,
                          ),
                        )
                      : Text(
                          widget.submitLabel ??
                              (widget.saveOnly ? '保存作答' : '提交答案'),
                          style: const TextStyle(
                            fontSize: 15,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                ),
              ),
          ],
        ],
      ],
    );
  }

  Widget _buildTags() {
    final List<Widget> tags = <Widget>[
      SeTag(
        SeQuestionType.label(_question.questionType),
        color: SePalette.primary,
      ),
      if (_question.moduleName != null)
        SeTag(
          _question.moduleName!,
          color: SePalette.subInk,
          icon: Icons.folder_outlined,
        ),
      if (_question.difficulty > 0)
        SeTag(
          SeDifficulty.label(_question.difficulty),
          color: SePalette.warning,
          icon: Icons.speed_outlined,
        ),
      if (_question.score > 0)
        SeTag(
          '${seFormatScore(_question.score)} 分',
          color: SePalette.success,
          icon: Icons.workspace_premium_outlined,
        ),
      if (_question.sourceLabel.isNotEmpty)
        SeTag(
          _question.sourceLabel,
          color: SePalette.subInk,
          icon: Icons.event_outlined,
        ),
      for (final String point in _question.knowledgePointList)
        SeTag(point, color: SePalette.primary, icon: Icons.lightbulb_outline),
    ];
    return Wrap(spacing: 6, runSpacing: 6, children: tags);
  }

  Widget _buildOptions() {
    final List<SeOption> options = _question.displayOptions;
    final Set<String> correctSet = seOptionSet(widget.result?.answer);
    return Column(
      children: <Widget>[
        for (final SeOption option in options)
          _SeOptionTile(
            option: option,
            selected: _selected.contains(option.optionNo),
            correct: correctSet.contains(option.optionNo),
            graded: widget.result != null,
            enabled: !_locked,
            onTap: () => _toggleOption(option.optionNo),
          ),
      ],
    );
  }

  Widget _buildTextInput() {
    final bool multiline = _question.questionType == SeQuestionType.shortAnswer;
    return TextField(
      controller: _textController,
      enabled: !_locked,
      minLines: multiline ? 5 : 1,
      maxLines: multiline ? 8 : 3,
      maxLength: multiline ? 3000 : 200,
      style: const TextStyle(fontSize: 15, height: 1.6),
      onChanged: (String value) {
        widget.onChanged?.call(value.trim());
        if (_saved) setState(() => _saved = false);
      },
      decoration: InputDecoration(
        hintText: multiline ? '请输入答案要点' : '请输入答案，多个答案可用逗号分隔',
        hintStyle: const TextStyle(fontSize: 14, color: SePalette.subInk),
        filled: true,
        fillColor: SePalette.surface,
        counterText: '',
        contentPadding: const EdgeInsets.all(14),
        enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(10),
          borderSide: const BorderSide(color: SePalette.line),
        ),
        focusedBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(10),
          borderSide: const BorderSide(color: SePalette.primary, width: 1.4),
        ),
        disabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(10),
          borderSide: const BorderSide(color: SePalette.line),
        ),
      ),
    );
  }

  void _toggleOption(String optionNo) {
    if (_locked) return;
    setState(() {
      if (_isMulti) {
        if (!_selected.remove(optionNo)) _selected.add(optionNo);
      } else {
        _selected
          ..clear()
          ..add(optionNo);
      }
      _saved = false;
    });
    widget.onChanged?.call(_answerText);
  }

  Future<void> _submit() async {
    final String answer = _answerText;
    if (answer.isEmpty) {
      seToast(context, '请先作答');
      return;
    }
    setState(() => _submitting = true);
    final String? error = await widget.onSubmit(answer);
    if (!mounted) return;
    setState(() => _submitting = false);
    if (error != null) {
      seToast(context, error);
      return;
    }
    if (widget.result == null) {
      setState(() => _saved = true);
    }
  }
}

class _SeOptionTile extends StatelessWidget {
  const _SeOptionTile({
    required this.option,
    required this.selected,
    required this.correct,
    required this.graded,
    required this.enabled,
    required this.onTap,
  });

  final SeOption option;
  final bool selected;
  final bool correct;
  final bool graded;
  final bool enabled;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final bool wrong = graded && selected && !correct;
    final bool isCorrect = graded && correct;
    final Color color = isCorrect
        ? SePalette.success
        : wrong
        ? SePalette.danger
        : selected
        ? SePalette.primary
        : SePalette.line;
    final Color background = isCorrect
        ? SePalette.successSoft
        : wrong
        ? SePalette.dangerSoft
        : selected
        ? SePalette.primarySoft
        : Colors.white;

    return Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: Material(
        color: Colors.transparent,
        child: InkWell(
          onTap: enabled ? onTap : null,
          borderRadius: BorderRadius.circular(10),
          child: AnimatedContainer(
            duration: const Duration(milliseconds: 160),
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 12),
            decoration: BoxDecoration(
              color: background,
              borderRadius: BorderRadius.circular(10),
              border: Border.all(
                color: selected || isCorrect || wrong
                    ? color
                    : SePalette.line,
              ),
            ),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[
                Container(
                  width: 24,
                  height: 24,
                  alignment: Alignment.center,
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    color: selected || isCorrect || wrong
                        ? color
                        : SePalette.surface,
                    border: Border.all(
                      color: selected || isCorrect || wrong
                          ? color
                          : SePalette.line,
                    ),
                  ),
                  child: Text(
                    switch (option.optionNo) {
                      'T' => '√',
                      'F' => '×',
                      _ => option.optionNo,
                    },
                    style: TextStyle(
                      fontSize: 12,
                      fontWeight: FontWeight.w700,
                      color: selected || isCorrect || wrong
                          ? Colors.white
                          : SePalette.subInk,
                    ),
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: Text(
                    option.content,
                    style: const TextStyle(
                      fontSize: 14,
                      height: 1.5,
                      color: SePalette.ink,
                    ),
                  ),
                ),
                if (isCorrect) ...<Widget>[
                  const SizedBox(width: 6),
                  const Icon(
                    Icons.check_circle,
                    size: 18,
                    color: SePalette.success,
                  ),
                ] else if (wrong) ...<Widget>[
                  const SizedBox(width: 6),
                  const Icon(
                    Icons.cancel,
                    size: 18,
                    color: SePalette.danger,
                  ),
                ],
              ],
            ),
          ),
        ),
      ),
    );
  }
}
