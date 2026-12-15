import 'package:app_core/app_core.dart';
import 'package:app_ui/app_ui.dart';
import 'package:material_ui/material_ui.dart';

import '../data/models/soft_exam_enums.dart';
import '../data/models/soft_exam_models.dart';
import '../domain/soft_exam_repository.dart';
import '../utils/soft_exam_error.dart';
import '../utils/soft_exam_format.dart';
import '../utils/soft_exam_theme.dart';
import 'widgets/se_essay_form.dart';

/// 论文详情（只读）：草稿、已提交与已评分论文的统一查看页。
class EssayDetailPage extends StatefulWidget {
  const EssayDetailPage({super.key, required this.essayId});

  final int essayId;

  @override
  State<EssayDetailPage> createState() => _EssayDetailPageState();
}

class _EssayDetailPageState extends State<EssayDetailPage> {
  late final SoftExamRepository _repository;

  bool _loading = true;
  String? _error;
  SeEssayDetail? _essay;
  SeQuestion? _question;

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
      final SeEssayDetail? essay = await _repository.getEssayDetail(
        widget.essayId,
      );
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
    return AppPage(title: '论文详情', child: _buildBody());
  }

  Widget _buildBody() {
    if (_loading) return const StateView.loading(message: '正在加载论文…');

    final SeEssayDetail? essay = _essay;
    if (essay == null) {
      return StateView(
        type: AppStateType.error,
        title: '论文加载失败',
        message: _error,
        actionLabel: '重试',
        onAction: _load,
      );
    }

    final SeQuestion? question = _question;
    return ListView(
      padding: const EdgeInsets.fromLTRB(16, 12, 16, 28),
      children: <Widget>[
        if (question != null)
          SeEssayForm(
            repository: _repository,
            question: question,
            initialEssay: essay,
            readOnly: true,
          )
        else
          _EssayReadOnly(essay: essay),
      ],
    );
  }
}

class _EssayReadOnly extends StatelessWidget {
  const _EssayReadOnly({required this.essay});

  final SeEssayDetail essay;

  @override
  Widget build(BuildContext context) {
    final String comment = essay.reviewComment?.trim() ?? '';
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: <Widget>[
        Row(
          children: <Widget>[
            SeTag(SeEssayStatus.label(essay.status), color: SePalette.primary),
            if (essay.status == SeEssayStatus.reviewed) ...<Widget>[
              const SizedBox(width: 8),
              SeTag(
                '${seFormatScore(essay.score)} 分',
                color: SePalette.success,
                icon: Icons.workspace_premium_outlined,
              ),
            ],
            const Spacer(),
            Text(
              '${essay.wordCount} 字',
              style: const TextStyle(fontSize: 12, color: SePalette.subInk),
            ),
          ],
        ),
        const SizedBox(height: 14),
        _block('论文标题', essay.title ?? '未命名论文'),
        const SizedBox(height: 10),
        _block('摘要', essay.abstractText ?? ''),
        const SizedBox(height: 10),
        _block('正文', essay.content ?? ''),
        if (comment.isNotEmpty) ...<Widget>[
          const SizedBox(height: 10),
          _block('评阅意见', comment),
        ],
        const SizedBox(height: 14),
        Text(
          '更新于 ${seFormatTime(essay.updatedAt)}',
          style: const TextStyle(fontSize: 11, color: SePalette.subInk),
        ),
      ],
    );
  }

  Widget _block(String label, String text) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: SePalette.line),
      ),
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
          const SizedBox(height: 6),
          Text(
            text.trim().isEmpty ? '--' : text,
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
