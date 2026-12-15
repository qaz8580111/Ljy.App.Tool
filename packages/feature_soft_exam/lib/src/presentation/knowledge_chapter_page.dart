import 'package:app_core/app_core.dart';
import 'package:app_ui/app_ui.dart';
import 'package:business_api/business_api.dart';
import 'package:material_ui/material_ui.dart';

import '../data/models/soft_exam_knowledge_models.dart';
import '../domain/soft_exam_repository.dart';
import '../utils/soft_exam_error.dart';
import '../utils/soft_exam_theme.dart';

/// 章节知识点：列出科目全部章节，点击后进入该章节的随机知识点阅读页。
class KnowledgeChapterPage extends StatefulWidget {
  const KnowledgeChapterPage({
    super.key,
    required this.subjectCode,
    this.subjectName,
  });

  final String subjectCode;
  final String? subjectName;

  @override
  State<KnowledgeChapterPage> createState() => _KnowledgeChapterPageState();
}

class _KnowledgeChapterPageState extends State<KnowledgeChapterPage> {
  late final SoftExamRepository _repository;
  late final RouteService _router;

  bool _loading = true;
  String? _error;
  List<SeKnowledgeChapter> _chapters = const <SeKnowledgeChapter>[];

  @override
  void initState() {
    super.initState();
    _repository = ServiceLocator.instance.locate<SoftExamRepository>();
    _router = ServiceLocator.instance.locate<RouteService>();
    _load();
  }

  Future<void> _load() async {
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final List<SeKnowledgeChapter> chapters =
          await _repository.getKnowledgeChapters(widget.subjectCode);
      if (!mounted) return;
      setState(() {
        _chapters = chapters;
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

  void _openChapter(SeKnowledgeChapter chapter) {
    _router.push(
      AppRoutes.softExamKnowledge(
        subjectCode: widget.subjectCode,
        subjectName: widget.subjectName,
        chapterName: chapter.chapterName,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return AppPage(title: '章节知识点', child: _buildBody());
  }

  Widget _buildBody() {
    if (_loading) {
      return const StateView.loading(message: '正在加载章节…');
    }
    final String? error = _error;
    if (error != null) {
      return StateView(
        type: AppStateType.error,
        title: '章节加载失败',
        message: error,
        actionLabel: '重试',
        onAction: _load,
      );
    }
    if (_chapters.isEmpty) {
      return StateView(
        title: '暂无章节',
        message: '当前科目尚未配置章节知识点',
        actionLabel: '刷新',
        onAction: _load,
      );
    }

    return ListView(
      padding: const EdgeInsets.fromLTRB(16, 12, 16, 28),
      children: <Widget>[
        if ((widget.subjectName ?? '').isNotEmpty) ...<Widget>[
          Text(
            widget.subjectName!,
            style: const TextStyle(
              fontSize: 13,
              color: SePalette.subInk,
            ),
          ),
          const SizedBox(height: 10),
        ],
        for (final SeKnowledgeChapter chapter in _chapters)
          _ChapterTile(chapter: chapter, onTap: () => _openChapter(chapter)),
      ],
    );
  }
}

class _ChapterTile extends StatelessWidget {
  const _ChapterTile({required this.chapter, required this.onTap});

  final SeKnowledgeChapter chapter;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return AppCard(
      margin: const EdgeInsets.only(bottom: 10),
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 14),
      onTap: onTap,
      child: Row(
        children: <Widget>[
          Container(
            width: 40,
            height: 40,
            alignment: Alignment.center,
            decoration: BoxDecoration(
              color: SePalette.primarySoft,
              borderRadius: BorderRadius.circular(10),
            ),
            child: Text(
              chapter.chapterNo.isEmpty ? '·' : chapter.chapterNo,
              style: const TextStyle(
                fontSize: 14,
                fontWeight: FontWeight.w700,
                color: SePalette.primary,
              ),
            ),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Text(
              chapter.chapterName,
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
              style: const TextStyle(
                fontSize: 15,
                fontWeight: FontWeight.w600,
                color: SePalette.ink,
              ),
            ),
          ),
          if (chapter.pointCount > 0) ...<Widget>[
            const SizedBox(width: 8),
            SeTag('${chapter.pointCount} 条', color: SePalette.subInk),
          ],
          const SizedBox(width: 6),
          const Icon(
            Icons.chevron_right_rounded,
            size: 20,
            color: SePalette.subInk,
          ),
        ],
      ),
    );
  }
}
