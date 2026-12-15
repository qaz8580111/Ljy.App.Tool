import 'package:app_core/app_core.dart';
import 'package:app_ui/app_ui.dart';
import 'package:business_api/business_api.dart';
import 'package:flutter_quill/flutter_quill.dart';
import 'package:material_ui/material_ui.dart';

import '../../data/models/blog_models.dart';
import '../../domain/blog_repository.dart';
import '../../utils/blog_delta_html.dart';
import '../../utils/blog_error.dart';
import '../../utils/blog_options.dart';
import '../widgets/blog_field_box.dart';
import '../widgets/blog_rich_editor.dart';

/// 博文编辑页：字段维护 + 独立富文本正文编辑，与详情页完全分离。
class BlogArticleEditPage extends StatefulWidget {
  const BlogArticleEditPage({super.key, this.articleId});

  final int? articleId;

  @override
  State<BlogArticleEditPage> createState() => _BlogArticleEditPageState();
}

class _BlogArticleEditPageState extends State<BlogArticleEditPage> {
  static const TextStyle _itemStyle =
      TextStyle(fontSize: 14, color: Color(0xFF1F2329));

  late final BlogRepository _repository;
  late final RouteService _route;
  late final AuthService _auth;

  final TextEditingController _titleController = TextEditingController();
  final TextEditingController _prosController = TextEditingController();
  final QuillController _quillController = QuillController.basic();

  List<BlogTypeOption> _types = <BlogTypeOption>[];
  List<BlogTypeOption> _techs = <BlogTypeOption>[];
  List<BlogTypeOption> _tags = <BlogTypeOption>[];
  int? _typeId;
  int? _techId;
  Set<int> _tagIds = <int>{};
  int _status = 0;
  bool _isDraft = false;
  String _createTime = '';

  bool _loading = true;
  bool _saving = false;
  String? _error;

  @override
  void initState() {
    super.initState();
    final ServiceLocator locator = ServiceLocator.instance;
    _repository = locator.locate<BlogRepository>();
    _route = locator.locate<RouteService>();
    _auth = locator.locate<AuthService>();
    _load();
  }

  @override
  void dispose() {
    _titleController.dispose();
    _prosController.dispose();
    _quillController.dispose();
    super.dispose();
  }

  Future<void> _load() async {
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final List<List<BlogTypeOption>> options =
          await Future.wait<List<BlogTypeOption>>(<Future<List<BlogTypeOption>>>[
        _repository.fetchTypeOptions(BlogModuleKind.noteType),
        _repository.fetchTypeOptions(BlogModuleKind.techType),
        _repository.fetchTypeOptions(BlogModuleKind.tagType),
      ]);
      _types = options[0];
      _techs = options[1];
      _tags = options[2];

      final int? id = widget.articleId;
      if (id != null) {
        final BlogArticleDetail detail =
            await _repository.fetchDetail(BlogModuleKind.article, id);
        _titleController.text = detail.title;
        _prosController.text = detail.pros;
        _quillController.document = blogHtmlToDocument(detail.contentHtml);
        _status = detail.status;
        _isDraft = detail.isDraft;
        _createTime = detail.createTime;
        _typeId = detail.typeId > 0 ? detail.typeId : null;
        _techId = detail.techId > 0 ? detail.techId : null;
        _tagIds = detail.tagIds.toSet();
        blogEnsureOption(_types, _typeId, detail.typeName);
        blogEnsureOption(_techs, _techId, detail.techName);
        for (final int tagId in detail.tagIds) {
          blogEnsureOption(_tags, tagId, detail.tagName);
        }
      }
      if (!mounted) return;
      setState(() => _loading = false);
    } on Object catch (error) {
      if (!mounted) return;
      setState(() {
        _loading = false;
        _error = blogErrorText(error);
      });
    }
  }

  Future<void> _save() async {
    final String title = _titleController.text.trim();
    if (title.isEmpty) {
      _toast('请输入标题');
      return;
    }
    FocusScope.of(context).unfocus();
    setState(() => _saving = true);
    try {
      await _repository.saveBlog(
        id: widget.articleId,
        title: title,
        pros: _prosController.text.trim(),
        contentHtml: blogDocumentToHtml(_quillController.document),
        typeId: _typeId ?? 0,
        techId: _techId ?? 0,
        tagIds: _tagIds.toList(),
        status: _status,
        isDraft: _isDraft,
        createTime: _createTime,
        token: _auth.userId,
      );
      if (!mounted) return;
      _route.pop<bool>(true);
    } on Object catch (error) {
      if (!mounted) return;
      setState(() => _saving = false);
      _toast(blogErrorText(error));
    }
  }

  void _toast(String message) {
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(
        SnackBar(
          content: Text(message),
          behavior: SnackBarBehavior.floating,
          duration: const Duration(milliseconds: 1800),
        ),
      );
  }

  @override
  Widget build(BuildContext context) {
    return AppPage(
      title: widget.articleId == null ? '新建博文' : '编辑博文',
      actions: <Widget>[
        TextButton(
          onPressed: _loading || _saving || _error != null ? null : _save,
          child: Text(
            _saving ? '保存中…' : '保存',
            style: TextStyle(
              fontSize: 15,
              fontWeight: FontWeight.w600,
              color: _loading || _saving || _error != null
                  ? const Color(0xFFB0B0B8)
                  : const Color(0xFF2F6BFF),
            ),
          ),
        ),
      ],
      child: _buildBody(),
    );
  }

  Widget _buildBody() {
    if (_loading) {
      return const StateView.loading(message: '加载中…');
    }
    final String? error = _error;
    if (error != null) {
      return StateView(
        type: AppStateType.error,
        title: '加载失败',
        message: error,
        actionLabel: '重试',
        onAction: _load,
      );
    }

    return ListView(
      padding: const EdgeInsets.fromLTRB(16, 16, 16, 40),
      keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
      children: <Widget>[
        BlogLabeledField(
          label: '标题',
          required: true,
          child: TextField(
            controller: _titleController,
            maxLines: 1,
            textInputAction: TextInputAction.next,
            decoration: blogInputDecoration('请输入标题'),
          ),
        ),
        const SizedBox(height: 16),
        BlogLabeledField(
          label: '摘要',
          child: TextField(
            controller: _prosController,
            maxLines: 3,
            minLines: 2,
            decoration: blogInputDecoration('选填，列表与详情页会展示摘要'),
          ),
        ),
        const SizedBox(height: 16),
        Row(
          children: <Widget>[
            Expanded(
              child: BlogLabeledField(
                label: '分类',
                child: BlogDropdownField<int>(
                  label: '分类',
                  value: _typeId,
                  hint: '选择分类',
                  items: _dropdownItems(_types),
                  onChanged: (int? value) => setState(() => _typeId = value),
                ),
              ),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: BlogLabeledField(
                label: '技术',
                child: BlogDropdownField<int>(
                  label: '技术',
                  value: _techId,
                  hint: '选择技术',
                  items: _dropdownItems(_techs),
                  onChanged: (int? value) => setState(() => _techId = value),
                ),
              ),
            ),
          ],
        ),
        const SizedBox(height: 16),
        BlogLabeledField(
          label: '标签',
          child: BlogTagSelector(
            options: _tags,
            selected: _tagIds,
            onChanged: (Set<int> value) => setState(() => _tagIds = value),
          ),
        ),
        const SizedBox(height: 16),
        BlogLabeledField(
          label: '正文',
          child: BlogRichEditor(controller: _quillController),
        ),
        const SizedBox(height: 22),
        SizedBox(
          height: 46,
          child: FilledButton(
            onPressed: _saving ? null : _save,
            style: FilledButton.styleFrom(
              minimumSize: const Size(0, 46),
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(12),
              ),
            ),
            child: Text(
              _saving ? '保存中…' : '保存',
              style: const TextStyle(
                fontSize: 15,
                fontWeight: FontWeight.w600,
              ),
            ),
          ),
        ),
      ],
    );
  }

  List<DropdownMenuItem<int>> _dropdownItems(List<BlogTypeOption> options) {
    return <DropdownMenuItem<int>>[
      for (final BlogTypeOption option in options)
        DropdownMenuItem<int>(
          value: option.id,
          child: Text(
            option.name,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: _itemStyle,
          ),
        ),
    ];
  }
}
