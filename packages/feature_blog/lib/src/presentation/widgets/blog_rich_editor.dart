import 'package:flutter_quill/flutter_quill.dart';
import 'package:material_ui/material_ui.dart';

/// 紧凑型富文本编辑器：自带自定义工具栏，避免依赖 flutter_quill 的本地化资源。
class BlogRichEditor extends StatefulWidget {
  const BlogRichEditor({
    super.key,
    required this.controller,
    this.minHeight = 240,
  });

  final QuillController controller;
  final double minHeight;

  @override
  State<BlogRichEditor> createState() => _BlogRichEditorState();
}

class _BlogRichEditorState extends State<BlogRichEditor> {
  static const Color _accent = Color(0xFF2F6BFF);
  static const Color _borderColor = Color(0xFFE5E7EB);
  static const Color _iconColor = Color(0xFF4B4B52);

  late final FocusNode _focusNode;
  late final ScrollController _scrollController;

  @override
  void initState() {
    super.initState();
    _focusNode = FocusNode();
    _scrollController = ScrollController();
  }

  @override
  void dispose() {
    _focusNode.dispose();
    _scrollController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Container(
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: _borderColor),
      ),
      clipBehavior: Clip.antiAlias,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: <Widget>[
          _buildToolbar(),
          const Divider(height: 1, color: _borderColor),
          Padding(
            padding: const EdgeInsets.fromLTRB(12, 12, 12, 12),
            child: QuillEditor(
              controller: widget.controller,
              focusNode: _focusNode,
              scrollController: _scrollController,
              config: QuillEditorConfig(
                scrollable: false,
                padding: EdgeInsets.zero,
                minHeight: widget.minHeight,
                placeholder: '请输入正文…',
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildToolbar() {
    return AnimatedBuilder(
      animation: widget.controller,
      builder: (BuildContext context, Widget? child) {
        final bool canUndo = widget.controller.hasUndo;
        final bool canRedo = widget.controller.hasRedo;
        return SingleChildScrollView(
          scrollDirection: Axis.horizontal,
          padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 6),
          child: Row(
            children: <Widget>[
              _iconButton(
                Icons.undo,
                tooltip: '撤销',
                onTap: canUndo ? widget.controller.undo : null,
              ),
              _iconButton(
                Icons.redo,
                tooltip: '重做',
                onTap: canRedo ? widget.controller.redo : null,
              ),
              _divider(),
              _textButton(
                'H1',
                active: _isActive(Attribute.h1),
                onTap: () => _toggle(Attribute.h1),
              ),
              _textButton(
                'H2',
                active: _isActive(Attribute.h2),
                onTap: () => _toggle(Attribute.h2),
              ),
              _textButton(
                'H3',
                active: _isActive(Attribute.h3),
                onTap: () => _toggle(Attribute.h3),
              ),
              _textButton(
                '正文',
                active: !_hasHeader(),
                onTap: _clearHeader,
              ),
              _divider(),
              _iconButton(
                Icons.format_bold,
                tooltip: '加粗',
                active: _isActive(Attribute.bold),
                onTap: () => _toggle(Attribute.bold),
              ),
              _iconButton(
                Icons.format_italic,
                tooltip: '斜体',
                active: _isActive(Attribute.italic),
                onTap: () => _toggle(Attribute.italic),
              ),
              _iconButton(
                Icons.format_underlined,
                tooltip: '下划线',
                active: _isActive(Attribute.underline),
                onTap: () => _toggle(Attribute.underline),
              ),
              _iconButton(
                Icons.format_strikethrough,
                tooltip: '删除线',
                active: _isActive(Attribute.strikeThrough),
                onTap: () => _toggle(Attribute.strikeThrough),
              ),
              _divider(),
              _iconButton(
                Icons.format_list_bulleted,
                tooltip: '无序列表',
                active: _isActive(Attribute.ul),
                onTap: () => _toggleList(Attribute.ul),
              ),
              _iconButton(
                Icons.format_list_numbered,
                tooltip: '有序列表',
                active: _isActive(Attribute.ol),
                onTap: () => _toggleList(Attribute.ol),
              ),
              _iconButton(
                Icons.format_quote,
                tooltip: '引用',
                active: _isActive(Attribute.blockQuote),
                onTap: () => _toggle(Attribute.blockQuote),
              ),
              _iconButton(
                Icons.code,
                tooltip: '代码块',
                active: _isActive(Attribute.codeBlock),
                onTap: () => _toggle(Attribute.codeBlock),
              ),
              _iconButton(
                Icons.format_clear,
                tooltip: '清除格式',
                onTap: _clearFormat,
              ),
            ],
          ),
        );
      },
    );
  }

  Widget _iconButton(
    IconData icon, {
    required VoidCallback? onTap,
    bool active = false,
    String? tooltip,
  }) {
    final Widget button = InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(8),
      child: Container(
        width: 36,
        height: 32,
        decoration: BoxDecoration(
          color: active ? _accent.withValues(alpha: 0.12) : Colors.transparent,
          borderRadius: BorderRadius.circular(8),
        ),
        child: Icon(
          icon,
          size: 19,
          color: onTap == null
              ? const Color(0xFFC4C7CE)
              : (active ? _accent : _iconColor),
        ),
      ),
    );
    if (tooltip == null) return button;
    return Tooltip(message: tooltip, child: button);
  }

  Widget _textButton(
    String text, {
    required bool active,
    required VoidCallback onTap,
  }) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(8),
      child: Container(
        height: 32,
        padding: const EdgeInsets.symmetric(horizontal: 8),
        alignment: Alignment.center,
        decoration: BoxDecoration(
          color: active ? _accent.withValues(alpha: 0.12) : Colors.transparent,
          borderRadius: BorderRadius.circular(8),
        ),
        child: Text(
          text,
          style: TextStyle(
            fontSize: 12,
            fontWeight: FontWeight.w600,
            color: active ? _accent : _iconColor,
          ),
        ),
      ),
    );
  }

  Widget _divider() {
    return Container(
      width: 1,
      height: 18,
      margin: const EdgeInsets.symmetric(horizontal: 4),
      color: const Color(0xFFEBECEF),
    );
  }

  bool _isActive(Attribute attribute) {
    final Attribute? current =
        widget.controller.getSelectionStyle().attributes[attribute.key];
    if (current == null) return false;
    return current.value == attribute.value;
  }

  bool _hasHeader() {
    final Attribute? current =
        widget.controller.getSelectionStyle().attributes[Attribute.header.key];
    return current != null && current.value != null;
  }

  void _toggle(Attribute attribute) {
    final bool active = _isActive(attribute);
    widget.controller.formatSelection(
      active ? Attribute.clone(attribute, null) : attribute,
    );
  }

  void _toggleList(Attribute list) {
    final Attribute? current =
        widget.controller.getSelectionStyle().attributes[Attribute.ul.key];
    if (current != null && current.value == list.value) {
      widget.controller.formatSelection(Attribute.clone(list, null));
      return;
    }
    if (current != null) {
      widget.controller
          .formatSelection(Attribute.clone(Attribute.ul, null));
    }
    widget.controller.formatSelection(list);
  }

  void _clearHeader() {
    widget.controller.formatSelection(Attribute.header);
  }

  void _clearFormat() {
    const List<Attribute> attributes = <Attribute>[
      Attribute.bold,
      Attribute.italic,
      Attribute.underline,
      Attribute.strikeThrough,
      Attribute.blockQuote,
      Attribute.codeBlock,
      Attribute.header,
      Attribute.ul,
      Attribute.ol,
    ];
    for (final Attribute attribute in attributes) {
      widget.controller
          .formatSelection(Attribute.clone(attribute, null));
    }
  }
}
