import 'package:material_ui/material_ui.dart';

import '../../data/models/soft_exam_models.dart';
import '../../utils/soft_exam_format.dart';
import '../../utils/soft_exam_theme.dart';

/// 单题判分结果：正确 / 部分得分 / 错误，并展示参考答案与解析。
class SeResultPanel extends StatelessWidget {
  const SeResultPanel({super.key, required this.result});

  final SeSubmitAnswerResult result;

  @override
  Widget build(BuildContext context) {
    final bool correct = result.isCorrect;
    final bool partial = result.isGraded && !correct && result.score > 0;
    final Color color = correct
        ? SePalette.success
        : partial
        ? SePalette.warning
        : SePalette.danger;
    final Color background = correct
        ? SePalette.successSoft
        : partial
        ? SePalette.warningSoft
        : SePalette.dangerSoft;
    final String title = !result.isGraded
        ? '已提交'
        : correct
        ? '回答正确'
        : partial
        ? '部分得分'
        : '回答错误';

    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: background,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: color.withValues(alpha: 0.24)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Row(
            children: <Widget>[
              Icon(
                correct
                    ? Icons.check_circle_outline
                    : partial
                    ? Icons.info_outline
                    : Icons.cancel_outlined,
                size: 18,
                color: color,
              ),
              const SizedBox(width: 6),
              Text(
                title,
                style: TextStyle(
                  fontSize: 14,
                  fontWeight: FontWeight.w600,
                  color: color,
                ),
              ),
              const Spacer(),
              Text(
                '${seFormatScore(result.score)} / ${seFormatScore(result.maxScore)} 分',
                style: TextStyle(
                  fontSize: 13,
                  fontWeight: FontWeight.w600,
                  color: color,
                ),
              ),
            ],
          ),
          if (result.answer != null && result.answer!.trim().isNotEmpty) ...<Widget>[
            const SizedBox(height: 12),
            const Text(
              '参考答案',
              style: TextStyle(
                fontSize: 12,
                fontWeight: FontWeight.w600,
                color: SePalette.subInk,
              ),
            ),
            const SizedBox(height: 4),
            SelectableText(
              result.answer!,
              style: const TextStyle(
                fontSize: 14,
                height: 1.6,
                color: SePalette.ink,
              ),
            ),
          ],
          if (result.analysis != null && result.analysis!.trim().isNotEmpty) ...<Widget>[
            const SizedBox(height: 12),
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
              result.analysis!,
              style: const TextStyle(
                fontSize: 14,
                height: 1.65,
                color: SePalette.ink,
              ),
            ),
          ],
          if (result.knowledgePointList.isNotEmpty) ...<Widget>[
            const SizedBox(height: 12),
            Wrap(
              spacing: 6,
              runSpacing: 6,
              children: <Widget>[
                for (final String point in result.knowledgePointList)
                  SeTag(point, icon: Icons.lightbulb_outline),
              ],
            ),
          ],
        ],
      ),
    );
  }
}
