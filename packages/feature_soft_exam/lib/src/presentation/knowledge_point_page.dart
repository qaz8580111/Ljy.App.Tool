import 'package:app_core/app_core.dart';
import 'package:app_ui/app_ui.dart';
import 'package:material_ui/material_ui.dart';

import '../data/models/soft_exam_knowledge_models.dart';
import '../domain/soft_exam_repository.dart';
import '../utils/soft_exam_error.dart';
import '../utils/soft_exam_theme.dart';

/// 知识点随机阅读页：全科目随机或指定章节随机，支持上一条 / 下一条。
///
/// 翻页游标完全由服务端返回的 `Seed + Index` 决定，本地不缓存知识点，
/// 保证「上一条」拿到的是同一次随机序列里的相邻项。
class KnowledgePointPage extends StatefulWidget {
  const KnowledgePointPage({
    super.key,
    required this.subjectCode,
    this.subjectName,
    this.chapterName,
  });

  final String subjectCode;
  final String? subjectName;
  final String? chapterName;

  @override
  State<KnowledgePointPage> createState() => _KnowledgePointPageState();
}

class _KnowledgePointPageState extends State<KnowledgePointPage> {
  late final SoftExamRepository _repository;

  bool _loading = true;
  String? _error;
  SeKnowledgePointRandomResult? _result;

  bool get _inChapter => (widget.chapterName ?? '').isNotEmpty;

  @override
  void initState() {
    super.initState();
    _repository = ServiceLocator.instance.locate<SoftExamRepository>();
    _load(index: 0);
  }

  Future<void> _load({required int index, int? seed}) async {
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final SeKnowledgePointRandomResult result =
          await _repository.getRandomKnowledgePoint(
            subjectCode: widget.subjectCode,
            chapterName: widget.chapterName,
            seed: seed,
            index: index,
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

  /// 上一条 / 下一条沿用当前 seed，只在同一次随机序列内移动。
  void _move(int delta) {
    final SeKnowledgePointRandomResult? result = _result;
    if (result == null) return;
    _load(index: result.index + delta, seed: result.seed);
  }

  /// 换一批：丢弃 seed 重新随机。
  void _shuffle() => _load(index: 0);

  @override
  Widget build(BuildContext context) {
    return AppPage(
      title: _inChapter ? '章节知识点' : '随机知识点',
      actions: <Widget>[
        TextButton(
          onPressed: _loading ? null : _shuffle,
          child: const Text('换一批'),
        ),
      ],
      child: _buildBody(),
    );
  }

  Widget _buildBody() {
    if (_loading) {
      return const StateView.loading(message: '正在抽取知识点…');
    }
    final String? error = _error;
    if (error != null) {
      return StateView(
        type: AppStateType.error,
        title: '知识点加载失败',
        message: error,
        actionLabel: '重试',
        onAction: _shuffle,
      );
    }
    final SeKnowledgePointRandomResult? result = _result;
    final SeKnowledgePoint? point = result?.item;
    if (result == null || point == null) {
      return StateView(
        title: '暂无知识点',
        message: _inChapter ? '该章节尚未录入知识点' : '当前科目尚未录入知识点',
        actionLabel: '换一批',
        onAction: _shuffle,
      );
    }

    return Column(
      children: <Widget>[
        Expanded(child: _buildContent(point)),
        _buildPager(result),
      ],
    );
  }

  Widget _buildContent(SeKnowledgePoint point) {
    final List<String> keywords = point.keywordList;
    final String subjectName = widget.subjectName?.trim() ?? '';
    final String breadcrumb =
        subjectName.isEmpty ? point.chapterLabel : '$subjectName · ${point.chapterLabel}';
    return ListView(
      padding: const EdgeInsets.fromLTRB(16, 12, 16, 20),
      children: <Widget>[
        Row(
          children: <Widget>[
            SeTag(point.typeLabel, color: SePalette.primary),
            const SizedBox(width: 8),
            Expanded(
              child: Text(
                breadcrumb,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                textAlign: TextAlign.right,
                style: const TextStyle(
                  fontSize: 12,
                  color: SePalette.subInk,
                ),
              ),
            ),
          ],
        ),
        const SizedBox(height: 12),
        Text(
          point.title,
          style: const TextStyle(
            fontSize: 19,
            height: 1.4,
            fontWeight: FontWeight.w700,
            color: SePalette.ink,
          ),
        ),
        const SizedBox(height: 12),
        AppCard(
          padding: const EdgeInsets.all(16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: <Widget>[
              if ((point.sectionName ?? '').isNotEmpty) ...<Widget>[
                Text(
                  point.sectionName!,
                  style: const TextStyle(
                    fontSize: 13,
                    fontWeight: FontWeight.w600,
                    color: SePalette.primary,
                  ),
                ),
                const SizedBox(height: 8),
              ],
              Text(
                point.content,
                style: const TextStyle(
                  fontSize: 15,
                  height: 1.75,
                  color: SePalette.ink,
                ),
              ),
            ],
          ),
        ),
        if (keywords.isNotEmpty) ...<Widget>[
          const SizedBox(height: 16),
          const SectionHeader(title: '关键词'),
          const SizedBox(height: 10),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: <Widget>[
              for (final String keyword in keywords)
                SeTag(keyword, color: SePalette.subInk),
            ],
          ),
        ],
      ],
    );
  }

  Widget _buildPager(SeKnowledgePointRandomResult result) {
    return Container(
      padding: const EdgeInsets.fromLTRB(16, 10, 16, 10),
      decoration: const BoxDecoration(
        color: SePalette.surface,
        border: Border(top: BorderSide(color: SePalette.line)),
      ),
      child: Row(
        children: <Widget>[
          Expanded(
            child: _PagerButton(
              label: '上一条',
              icon: Icons.chevron_left_rounded,
              iconFirst: true,
              onTap: result.hasPrev ? () => _move(-1) : null,
            ),
          ),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 12),
            child: Text(
              '${result.index + 1} / ${result.total}',
              style: const TextStyle(
                fontSize: 13,
                fontWeight: FontWeight.w600,
                color: SePalette.subInk,
              ),
            ),
          ),
          Expanded(
            child: _PagerButton(
              label: '下一条',
              icon: Icons.chevron_right_rounded,
              onTap: result.hasNext ? () => _move(1) : null,
            ),
          ),
        ],
      ),
    );
  }
}

class _PagerButton extends StatelessWidget {
  const _PagerButton({
    required this.label,
    required this.icon,
    required this.onTap,
    this.iconFirst = false,
  });

  final String label;
  final IconData icon;
  final VoidCallback? onTap;
  final bool iconFirst;

  @override
  Widget build(BuildContext context) {
    final bool enabled = onTap != null;
    final Color color = enabled ? SePalette.primary : SePalette.subInk;
    final List<Widget> children = <Widget>[
      Icon(icon, size: 20, color: color),
      const SizedBox(width: 2),
      Text(
        label,
        style: TextStyle(
          fontSize: 14,
          fontWeight: FontWeight.w600,
          color: color,
        ),
      ),
    ];
    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTap: onTap,
      child: Opacity(
        opacity: enabled ? 1 : 0.45,
        child: Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: iconFirst ? children : children.reversed.toList(),
        ),
      ),
    );
  }
}
