import 'package:material_ui/material_ui.dart';

import '../../data/models/soft_exam_enums.dart';
import '../../data/models/soft_exam_models.dart';
import '../../data/soft_exam_json.dart';
import '../../utils/soft_exam_theme.dart';

/// 只读解析面板：错题本回看与题目详情共用，不参与作答。
class SeSolutionSheet extends StatelessWidget {
  const SeSolutionSheet({super.key, required this.question});

  final SeQuestion question;

  @override
  Widget build(BuildContext context) {
    return SafeArea(
      top: false,
      child: SizedBox(
        height: MediaQuery.sizeOf(context).height * 0.78,
        child: Column(
          children: <Widget>[
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 14, 12, 6),
              child: Row(
                children: <Widget>[
                  const Text(
                    '题目解析',
                    style: TextStyle(
                      fontSize: 17,
                      fontWeight: FontWeight.w600,
                      color: SePalette.ink,
                    ),
                  ),
                  const Spacer(),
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
            Expanded(
              child: ListView(
                padding: const EdgeInsets.fromLTRB(20, 4, 20, 24),
                children: <Widget>[
                  Wrap(
                    spacing: 6,
                    runSpacing: 6,
                    children: <Widget>[
                      SeTag(
                        SeQuestionType.label(question.questionType),
                        color: SePalette.primary,
                      ),
                      if (question.moduleName != null)
                        SeTag(
                          question.moduleName!,
                          color: SePalette.subInk,
                          icon: Icons.folder_outlined,
                        ),
                      if (question.sourceLabel.isNotEmpty)
                        SeTag(
                          question.sourceLabel,
                          color: SePalette.subInk,
                          icon: Icons.event_outlined,
                        ),
                      for (final String point in question.knowledgePointList)
                        SeTag(
                          point,
                          color: SePalette.primary,
                          icon: Icons.lightbulb_outline,
                        ),
                    ],
                  ),
                  if (question.parentStem != null &&
                      question.parentStem!.trim().isNotEmpty) ...<Widget>[
                    const SizedBox(height: 14),
                    _MaterialBlock(text: question.parentStem!),
                  ],
                  const SizedBox(height: 14),
                  Text(
                    question.stem,
                    style: const TextStyle(
                      fontSize: 16,
                      height: 1.65,
                      fontWeight: FontWeight.w500,
                      color: SePalette.ink,
                    ),
                  ),
                  if (question.displayOptions.isNotEmpty) ...<Widget>[
                    const SizedBox(height: 12),
                    _OptionsReadonly(
                      options: question.displayOptions,
                      answer: question.answer,
                    ),
                  ],
                  for (int i = 0; i < question.children.length; i++) ...<Widget>[
                    const SizedBox(height: 18),
                    Text(
                      '第 ${i + 1} 小问',
                      style: const TextStyle(
                        fontSize: 13,
                        fontWeight: FontWeight.w600,
                        color: SePalette.primary,
                      ),
                    ),
                    const SizedBox(height: 6),
                    Text(
                      question.children[i].stem,
                      style: const TextStyle(
                        fontSize: 15,
                        height: 1.6,
                        color: SePalette.ink,
                      ),
                    ),
                    if (question.children[i].displayOptions.isNotEmpty) ...<Widget>[
                      const SizedBox(height: 10),
                      _OptionsReadonly(
                        options: question.children[i].displayOptions,
                        answer: question.children[i].answer,
                      ),
                    ],
                    if ((question.children[i].answer ?? '').isNotEmpty) ...<Widget>[
                      const SizedBox(height: 10),
                      _AnswerBlock(answer: question.children[i].answer!),
                    ],
                    if ((question.children[i].analysis ?? '').isNotEmpty) ...<Widget>[
                      const SizedBox(height: 8),
                      _AnalysisBlock(text: question.children[i].analysis!),
                    ],
                  ],
                  if ((question.answer ?? '').isNotEmpty) ...<Widget>[
                    const SizedBox(height: 16),
                    _AnswerBlock(answer: question.answer!),
                  ],
                  if ((question.analysis ?? '').isNotEmpty) ...<Widget>[
                    const SizedBox(height: 10),
                    _AnalysisBlock(text: question.analysis!),
                  ],
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _MaterialBlock extends StatelessWidget {
  const _MaterialBlock({required this.text});

  final String text;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: SePalette.surface,
        borderRadius: BorderRadius.circular(10),
        border: Border.all(color: SePalette.line),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          const Text(
            '案例材料',
            style: TextStyle(
              fontSize: 12,
              fontWeight: FontWeight.w600,
              color: SePalette.subInk,
            ),
          ),
          const SizedBox(height: 6),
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

class _OptionsReadonly extends StatelessWidget {
  const _OptionsReadonly({required this.options, required this.answer});

  final List<SeOption> options;
  final String? answer;

  @override
  Widget build(BuildContext context) {
    final Set<String> correctSet = seOptionSet(answer);
    return Column(
      children: <Widget>[
        for (final SeOption option in options)
          Container(
            margin: const EdgeInsets.only(bottom: 8),
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
            decoration: BoxDecoration(
              color: correctSet.contains(option.optionNo)
                  ? SePalette.successSoft
                  : Colors.white,
              borderRadius: BorderRadius.circular(8),
              border: Border.all(
                color: correctSet.contains(option.optionNo)
                    ? SePalette.success
                    : SePalette.line,
              ),
            ),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[
                Text(
                  option.optionNo,
                  style: TextStyle(
                    fontSize: 13,
                    fontWeight: FontWeight.w700,
                    color: correctSet.contains(option.optionNo)
                        ? SePalette.success
                        : SePalette.subInk,
                  ),
                ),
                const SizedBox(width: 8),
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
                if (correctSet.contains(option.optionNo))
                  const Icon(
                    Icons.check_circle,
                    size: 16,
                    color: SePalette.success,
                  ),
              ],
            ),
          ),
      ],
    );
  }
}

class _AnswerBlock extends StatelessWidget {
  const _AnswerBlock({required this.answer});

  final String answer;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: SePalette.successSoft,
        borderRadius: BorderRadius.circular(10),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          const Text(
            '参考答案',
            style: TextStyle(
              fontSize: 12,
              fontWeight: FontWeight.w600,
              color: SePalette.success,
            ),
          ),
          const SizedBox(height: 4),
          SelectableText(
            answer,
            style: const TextStyle(
              fontSize: 14,
              height: 1.6,
              color: SePalette.ink,
            ),
          ),
        ],
      ),
    );
  }
}

class _AnalysisBlock extends StatelessWidget {
  const _AnalysisBlock({required this.text});

  final String text;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: SePalette.surface,
        borderRadius: BorderRadius.circular(10),
        border: Border.all(color: SePalette.line),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          const Text(
            '解析',
            style: TextStyle(
              fontSize: 12,
              fontWeight: FontWeight.w600,
              color: SePalette.subInk,
            ),
          ),
          const SizedBox(height: 4),
          Text(
            text,
            style: const TextStyle(
              fontSize: 14,
              height: 1.65,
              color: SePalette.ink,
            ),
          ),
        ],
      ),
    );
  }
}
