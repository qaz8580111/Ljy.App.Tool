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

/// 随笔 / 日志编辑页：标题 + 所属分类 + 独立富文本正文。
class BlogNoteEditPage extends StatefulWidget {
  const BlogNoteEditPage({super.key, required this.kind, this.noteId});

  final BlogModuleKind kind;
  final int? noteId;

  @override
  State<BlogNoteEditPage> createState() => _BlogNoteEditPageState();
}

class _BlogNoteEditPageState extends State<BlogNoteEditPage> {
  static const TextStyle _itemStyle =
      TextStyle(fontSize: 14, color: Color(0xFF1F2329));

  late final BlogRepository _repository;
  late final RouteService _route;
  late final AuthService _auth;

  final TextEditingController _titleController = TextEditingController();
  final QuillController _quillController = QuillController.basic();

  List<BlogTypeOption> _types = <BlogTypeOption>[];
  int? _typeId;
  String _createTime = '';

  bool _loading = true;
  bool _saving = false;
  String? _error;

  BlogModuleKind get _typeKind => widget.kind == BlogModuleKind.fastNote
      ? BlogModuleKind.fastNoteType
      : BlogModuleKind.noteType;

  String get _contentLabel => widget.kind == BlogModuleKind.fastNote ? '随笔' : '日志';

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
    _quillController.dispose();
    super.dispose();
  }

  Future<void> _load() async {
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      _types = await _repository.fetchTypeOptions(_typeKind);
      final int? id = widget.noteId;
      if (id != null) {
        final BlogArticleDetail detail =
            await _repository.fetchDetail(widget.kind, id);
        _titleController.text = detail.title;
        _quillController.document = blogHtmlToDocument(detail.contentHtml);
        _typeId = detail.typeId > 0 ? detail.typeId : null;
        _createTime = detail.createTime;
        blogEnsureOption(_types, _typeId, detail.typeName);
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
      await _repository.saveNote(
        kind: widget.kind,
        id: widget.noteId,
        title: title,
        contentHtml: blogDocumentToHtml(_quillController.document),
        typeId: _typeId ?? 0,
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
      title: widget.noteId == null ? '写$_contentLabel' : '编辑$_contentLabel',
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
          label: '分类',
          child: BlogDropdownField<int>(
            label: '分类',
            value: _typeId,
            hint: '选择分类',
            items: <DropdownMenuItem<int>>[
              for (final BlogTypeOption option in _types)
                DropdownMenuItem<int>(
                  value: option.id,
                  child: Text(
                    option.name,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: _itemStyle,
                  ),
                ),
            ],
            onChanged: (int? value) => setState(() => _typeId = value),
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
}
