import 'package:app_core/app_core.dart';
import 'package:app_ui/app_ui.dart';
import 'package:business_api/business_api.dart';
import 'package:material_ui/material_ui.dart';

import '../data/models/blog_models.dart';
import '../domain/blog_repository.dart';
import '../utils/blog_error.dart';
import '../utils/blog_time.dart';
import 'widgets/blog_html_view.dart';

/// 详情页：只读渲染（标题 / 元信息 / HTML 正文），编辑能力跳到独立编辑页。
class BlogDetailPage extends StatefulWidget {
  const BlogDetailPage({super.key, required this.kind, required this.id});

  final BlogModuleKind kind;
  final int id;

  @override
  State<BlogDetailPage> createState() => _BlogDetailPageState();
}

class _BlogDetailPageState extends State<BlogDetailPage> {
  late final BlogRepository _repository;
  late final RouteService _route;

  BlogArticleDetail? _detail;
  bool _loading = true;
  String? _error;

  @override
  void initState() {
    super.initState();
    final ServiceLocator locator = ServiceLocator.instance;
    _repository = locator.locate<BlogRepository>();
    _route = locator.locate<RouteService>();
    _load();
  }

  Future<void> _load() async {
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final BlogArticleDetail detail =
          await _repository.fetchDetail(widget.kind, widget.id);
      if (!mounted) return;
      setState(() {
        _detail = detail;
        _loading = false;
      });
    } on Object catch (error) {
      if (!mounted) return;
      setState(() {
        _loading = false;
        _error = blogErrorText(error);
      });
    }
  }

  Future<void> _openEdit() async {
    final BlogArticleDetail? detail = _detail;
    if (detail == null) return;
    final String location = widget.kind.isArticle
        ? AppRoutes.blogEdit(id: detail.id)
        : AppRoutes.blogNoteEdit(widget.kind.typeNo, id: detail.id);
    final bool? saved = await _route.push<bool>(location);
    if (!mounted || saved != true) return;
    _load();
  }

  @override
  Widget build(BuildContext context) {
    final AuthService auth = ServiceLocator.instance.locate<AuthService>();
    return StreamBuilder<String?>(
      stream: auth.changes,
      initialData: auth.userId,
      builder: (BuildContext context, AsyncSnapshot<String?> snapshot) {
        final bool loggedIn = snapshot.data != null;
        return AppPage(
          title: _pageTitle,
          actions: <Widget>[
            if (loggedIn && _detail != null)
              TextButton(
                onPressed: _openEdit,
                child: const Text(
                  '编辑',
                  style: TextStyle(
                    fontSize: 15,
                    fontWeight: FontWeight.w600,
                    color: Color(0xFF2F6BFF),
                  ),
                ),
              ),
          ],
          child: _buildBody(),
        );
      },
    );
  }

  String get _pageTitle {
    switch (widget.kind) {
      case BlogModuleKind.article:
        return '博文详情';
      case BlogModuleKind.fastNote:
        return '随笔详情';
      case BlogModuleKind.diary:
        return '日志详情';
      case BlogModuleKind.noteType:
      case BlogModuleKind.techType:
      case BlogModuleKind.tagType:
      case BlogModuleKind.fastNoteType:
        return '详情';
    }
  }

  Widget _buildBody() {
    if (_loading) {
      return const StateView.loading(message: '加载中…');
    }
    final String? error = _error;
    if (error != null) {
      return StateView(
        type: AppStateType.error,
        title: '获取失败',
        message: error,
        actionLabel: '重试',
        onAction: _load,
      );
    }
    final BlogArticleDetail? detail = _detail;
    if (detail == null) {
      return const StateView(message: '内容不存在或已删除');
    }

    final List<String> chips = <String>[
      if (detail.typeName.isNotEmpty) detail.typeName,
      if (detail.techName.isNotEmpty) detail.techName,
      if (detail.tagName.isNotEmpty) detail.tagName,
    ];

    return ListView(
      padding: const EdgeInsets.fromLTRB(20, 20, 20, 40),
      children: <Widget>[
        Text(
          detail.title.isEmpty ? '无标题' : detail.title,
          style: const TextStyle(
            fontSize: 22,
            fontWeight: FontWeight.w700,
            height: 1.35,
            color: Color(0xFF111114),
          ),
        ),
        if (chips.isNotEmpty) ...<Widget>[
          const SizedBox(height: 12),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: <Widget>[
              for (final String chip in chips) _MetaChip(chip),
            ],
          ),
        ],
        const SizedBox(height: 10),
        Text(
          _timeText(detail),
          style: const TextStyle(fontSize: 12, color: Color(0xFFA6ABB3)),
        ),
        if (detail.pros.trim().isNotEmpty) ...<Widget>[
          const SizedBox(height: 18),
          Container(
            padding: const EdgeInsets.fromLTRB(14, 12, 14, 12),
            decoration: BoxDecoration(
              color: const Color(0xFFF2F5FF),
              borderRadius: BorderRadius.circular(12),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[
                const Text(
                  '摘要',
                  style: TextStyle(
                    fontSize: 12,
                    fontWeight: FontWeight.w600,
                    color: Color(0xFF5C7CFA),
                  ),
                ),
                const SizedBox(height: 6),
                Text(
                  detail.pros.trim(),
                  style: const TextStyle(
                    fontSize: 13,
                    height: 1.6,
                    color: Color(0xFF4B4B52),
                  ),
                ),
              ],
            ),
          ),
        ],
        const SizedBox(height: 18),
        const Divider(height: 1, color: Color(0xFFEDEEF1)),
        const SizedBox(height: 14),
        BlogHtmlView(
          html: detail.contentHtml,
          emptyText: widget.kind.isArticle ? '正文为空' : '内容为空',
        ),
        const SizedBox(height: 28),
        const Center(
          child: Text(
            'END',
            style: TextStyle(
              fontSize: 11,
              letterSpacing: 2,
              color: Color(0xFFC4C7CE),
            ),
          ),
        ),
      ],
    );
  }

  String _timeText(BlogArticleDetail detail) {
    final String created = blogFormatDateTime(detail.createTime);
    final String updated = blogFormatDateTime(detail.updateTime);
    if (created.isEmpty) return updated.isEmpty ? '' : '更新于 $updated';
    if (updated.isEmpty || updated == created) return '发布于 $created';
    return '发布于 $created · 更新于 $updated';
  }
}

class _MetaChip extends StatelessWidget {
  const _MetaChip(this.text);

  final String text;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
      decoration: BoxDecoration(
        color: const Color(0xFFF2F5FF),
        borderRadius: BorderRadius.circular(999),
      ),
      child: Text(
        text,
        style: const TextStyle(
          fontSize: 12,
          color: Color(0xFF4C6FFF),
          fontWeight: FontWeight.w500,
        ),
      ),
    );
  }
}
