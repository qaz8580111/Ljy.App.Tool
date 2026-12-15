import 'package:app_core/app_core.dart';
import 'package:app_ui/app_ui.dart';
import 'package:material_ui/material_ui.dart';

import '../data/models/soft_exam_enums.dart';
import '../data/models/soft_exam_models.dart';
import '../domain/soft_exam_repository.dart';
import '../utils/soft_exam_error.dart';
import '../utils/soft_exam_format.dart';
import '../utils/soft_exam_theme.dart';

/// 考试成绩：总分、分段得分与逐题作答记录。
class ExamResultPage extends StatefulWidget {
  const ExamResultPage({super.key, required this.batchNo});

  final String batchNo;

  @override
  State<ExamResultPage> createState() => _ExamResultPageState();
}

class _ExamResultPageState extends State<ExamResultPage> {
  late final SoftExamRepository _repository;

  bool _loading = true;
  String? _error;
  SeExamResult? _result;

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
      final SeExamResult result = await _repository.getExamResult(
        widget.batchNo,
      );
      if (!mounted) return;
      setState(() {
        _result = result;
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
    return AppPage(title: '考试成绩', child: _buildBody());
  }

  Widget _buildBody() {
    if (_loading) return const StateView.loading(message: '正在查询成绩…');
    final SeExamResult? result = _result;
    if (_error != null || result == null) {
      return StateView(
        type: AppStateType.error,
        title: '成绩加载失败',
        message: _error,
        actionLabel: '重试',
        onAction: _load,
      );
    }

    return ListView(
      padding: const EdgeInsets.fromLTRB(16, 12, 16, 28),
      children: <Widget>[
        _buildScoreCard(result),
        if (result.sections.isNotEmpty) ...<Widget>[
          const SizedBox(height: 18),
          const SectionHeader(title: '分段成绩'),
          const SizedBox(height: 8),
          for (final SeExamSection section in result.sections)
            _buildSectionRow(section),
        ],
        if (result.records.isNotEmpty) ...<Widget>[
          const SizedBox(height: 18),
          const SectionHeader(title: '答题记录'),
          const SizedBox(height: 8),
          ..._buildRecordGroups(result),
        ],
      ],
    );
  }

  Widget _buildScoreCard(SeExamResult result) {
    return Container(
      padding: const EdgeInsets.all(20),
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
          Row(
            children: <Widget>[
              const Text(
                '总分',
                style: TextStyle(fontSize: 13, color: Colors.white70),
              ),
              const Spacer(),
              Text(
                result.submitted
                    ? '已交卷'
                    : '未交卷',
                style: TextStyle(
                  fontSize: 12,
                  color: Colors.white.withValues(alpha: 0.85),
                ),
              ),
            ],
          ),
          const SizedBox(height: 6),
          Row(
            crossAxisAlignment: CrossAxisAlignment.end,
            children: <Widget>[
              Text(
                seFormatScore(result.totalScore),
                style: const TextStyle(
                  fontSize: 38,
                  height: 1.1,
                  fontWeight: FontWeight.w700,
                  color: Colors.white,
                ),
              ),
              Padding(
                padding: const EdgeInsets.only(bottom: 6, left: 4),
                child: Text(
                  '/ ${seFormatScore(result.maxScore)}',
                  style: TextStyle(
                    fontSize: 14,
                    color: Colors.white.withValues(alpha: 0.82),
                  ),
                ),
              ),
              const Spacer(),
              if (result.submittedAt != null)
                Text(
                  seFormatTime(result.submittedAt),
                  style: TextStyle(
                    fontSize: 11,
                    color: Colors.white.withValues(alpha: 0.82),
                  ),
                ),
            ],
          ),
          const SizedBox(height: 10),
          Text(
            '批次号 ${result.batchNo}',
            style: TextStyle(
              fontSize: 11,
              color: Colors.white.withValues(alpha: 0.7),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildSectionRow(SeExamSection section) {
    final String name = section.paperTypeName.isEmpty
        ? SePaperType.label(section.paperType)
        : section.paperTypeName;
    final Color statusColor = section.pending
        ? SePalette.warning
        : section.passed
        ? SePalette.success
        : SePalette.danger;
    final String statusText = section.pending
        ? '待评阅'
        : section.passed
        ? '通过'
        : '未通过';

    return AppCard(
      margin: const EdgeInsets.only(bottom: 10),
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 14),
      child: Row(
        children: <Widget>[
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[
                Text(
                  name,
                  style: const TextStyle(
                    fontSize: 14,
                    fontWeight: FontWeight.w600,
                    color: SePalette.ink,
                  ),
                ),
                const SizedBox(height: 4),
                Text(
                  '${seFormatScore(section.score)} / ${seFormatScore(section.maxScore)} 分',
                  style: const TextStyle(
                    fontSize: 12,
                    color: SePalette.subInk,
                  ),
                ),
              ],
            ),
          ),
          SeTag(statusText, color: statusColor),
        ],
      ),
    );
  }

  List<Widget> _buildRecordGroups(SeExamResult result) {
    final Map<int, List<SeExamRecord>> grouped = result.recordsByPaperType;
    final List<int> types = grouped.keys.toList()..sort();
    final List<Widget> widgets = <Widget>[];

    for (final int type in types) {
      final List<SeExamRecord> records = grouped[type]!;
      widgets.add(
        Padding(
          padding: const EdgeInsets.fromLTRB(4, 6, 4, 8),
          child: Row(
            children: <Widget>[
              Text(
                SePaperType.label(type),
                style: const TextStyle(
                  fontSize: 13,
                  fontWeight: FontWeight.w600,
                  color: SePalette.ink,
                ),
              ),
              const SizedBox(width: 6),
              Text(
                '${records.length} 题',
                style: const TextStyle(
                  fontSize: 12,
                  color: SePalette.subInk,
                ),
              ),
            ],
          ),
        ),
      );
      for (final SeExamRecord record in records) {
        widgets.add(_buildRecordTile(record));
      }
      widgets.add(const SizedBox(height: 8));
    }
    return widgets;
  }

  Widget _buildRecordTile(SeExamRecord record) {
    final Color scoreColor = record.isCorrect
        ? SePalette.success
        : record.score > 0
        ? SePalette.warning
        : SePalette.danger;

    return Container(
      margin: const EdgeInsets.only(bottom: 8),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(12),
      ),
      child: Theme(
        data: Theme.of(context).copyWith(dividerColor: Colors.transparent),
        child: ExpansionTile(
          tilePadding: const EdgeInsets.symmetric(horizontal: 14),
          childrenPadding: const EdgeInsets.fromLTRB(14, 0, 14, 14),
          expandedCrossAxisAlignment: CrossAxisAlignment.start,
          leading: SeTag(
            SeQuestionType.label(record.questionType),
            color: SePalette.primary,
          ),
          title: Text(
            record.stemPreview.isEmpty ? '第 ${record.questionId} 题' : record.stemPreview,
            maxLines: 2,
            overflow: TextOverflow.ellipsis,
            style: const TextStyle(
              fontSize: 14,
              height: 1.45,
              color: SePalette.ink,
            ),
          ),
          subtitle: Padding(
            padding: const EdgeInsets.only(top: 4),
            child: Text(
              '${seFormatScore(record.score)} / ${seFormatScore(record.maxScore)} 分',
              style: TextStyle(
                fontSize: 12,
                fontWeight: FontWeight.w600,
                color: scoreColor,
              ),
            ),
          ),
          children: <Widget>[
            _buildAnswerRow('你的答案', record.userAnswer),
            _buildAnswerRow('参考答案', record.answer),
            if ((record.analysis ?? '').trim().isNotEmpty)
              _buildAnswerRow('解析', record.analysis),
            if (record.knowledgePointList.isNotEmpty) ...<Widget>[
              const SizedBox(height: 8),
              Wrap(
                spacing: 6,
                runSpacing: 6,
                children: <Widget>[
                  for (final String point in record.knowledgePointList)
                    SeTag(
                      point,
                      color: SePalette.primary,
                      icon: Icons.lightbulb_outline,
                    ),
                ],
              ),
            ],
          ],
        ),
      ),
    );
  }

  Widget _buildAnswerRow(String label, String? value) {
    final String text = (value ?? '').trim();
    if (text.isEmpty) return const SizedBox.shrink();
    return Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Text(
            label,
            style: const TextStyle(
              fontSize: 12,
              fontWeight: FontWeight.w600,
              color: SePalette.subInk,
            ),
          ),
          const SizedBox(height: 3),
          Text(
            text,
            style: const TextStyle(
              fontSize: 13,
              height: 1.6,
              color: SePalette.ink,
            ),
          ),
        ],
      ),
    );
  }
}
