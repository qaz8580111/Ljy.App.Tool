import 'package:app_core/app_core.dart';
import 'package:app_ui/app_ui.dart';
import 'package:business_api/business_api.dart';
import 'package:material_ui/material_ui.dart';

import '../../data/models/blog_models.dart';
import '../../domain/blog_repository.dart';
import '../../utils/blog_error.dart';
import '../widgets/blog_field_box.dart';

/// 分类 / 技术 / 标签 / 随笔分类的通用编辑页。
class BlogTypeEditPage extends StatefulWidget {
  const BlogTypeEditPage({super.key, required this.kind, this.typeId});

  final BlogModuleKind kind;
  final int? typeId;

  @override
  State<BlogTypeEditPage> createState() => _BlogTypeEditPageState();
}

class _BlogTypeEditPageState extends State<BlogTypeEditPage> {
  late final BlogRepository _repository;
  late final RouteService _route;
  late final AuthService _auth;

  final TextEditingController _nameController = TextEditingController();
  final TextEditingController _remarkController = TextEditingController();

  bool _loading = false;
  bool _saving = false;
  String? _error;

  @override
  void initState() {
    super.initState();
    final ServiceLocator locator = ServiceLocator.instance;
    _repository = locator.locate<BlogRepository>();
    _route = locator.locate<RouteService>();
    _auth = locator.locate<AuthService>();
    if (widget.typeId != null) {
      _load();
    }
  }

  @override
  void dispose() {
    _nameController.dispose();
    _remarkController.dispose();
    super.dispose();
  }

  Future<void> _load() async {
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final BlogTypeDetail detail =
          await _repository.fetchType(widget.kind, widget.typeId!);
      _nameController.text = detail.name;
      _remarkController.text = detail.remark;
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
    final String name = _nameController.text.trim();
    if (name.isEmpty) {
      _toast('请输入名称');
      return;
    }
    FocusScope.of(context).unfocus();
    setState(() => _saving = true);
    try {
      await _repository.saveType(
        kind: widget.kind,
        id: widget.typeId,
        name: name,
        remark: _remarkController.text.trim(),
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
    final String action = widget.typeId == null ? '新建' : '编辑';
    return AppPage(
      title: '$action${widget.kind.label}',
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
          label: '名称',
          required: true,
          child: TextField(
            controller: _nameController,
            maxLines: 1,
            textInputAction: TextInputAction.next,
            decoration: blogInputDecoration('请输入${widget.kind.label}名称'),
          ),
        ),
        const SizedBox(height: 16),
        BlogLabeledField(
          label: '备注',
          child: TextField(
            controller: _remarkController,
            maxLines: 4,
            minLines: 2,
            decoration: blogInputDecoration('选填'),
          ),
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
