/// 富文本互转：
/// - 读取：服务端 HTML → Quill Document（进入编辑页时使用）；
/// - 保存：Quill Document → HTML（服务端统一存 HTML，详情页只读渲染）。
///
/// 仅覆盖编辑器工具栏实际会产出的标签（段落 / 标题 / 加粗 / 斜体 / 下划线 /
/// 删除线 / 行内代码 / 引用 / 有序无序列表 / 代码块 / 链接 / 图片），
/// 不引入额外转换依赖，避免版本冲突。
library;

import 'package:flutter_quill/flutter_quill.dart';
import 'package:flutter_quill_delta_from_html/flutter_quill_delta_from_html.dart';

Document blogHtmlToDocument(String html) {
  final String text = html.trim();
  if (text.isEmpty) return Document();
  try {
    final delta = HtmlToDelta().convert(text);
    final List<dynamic> ops = delta.toJson();
    if (ops.isEmpty) return Document();
    return Document.fromJson(ops);
  } on Object {
    final String plain = text
        .replaceAll(RegExp(r'<[^>]*>'), '')
        .replaceAll('&nbsp;', ' ')
        .trim();
    return Document.fromJson(<Map<String, Object>>[
      <String, Object>{'insert': '$plain\n'},
    ]);
  }
}

String blogDocumentToHtml(Document document) {
  final _BlogHtmlWriter writer = _BlogHtmlWriter();
  for (final dynamic raw in document.toDelta().toJson()) {
    if (raw is! Map) continue;
    final Object? insert = raw['insert'];
    final Map<String, dynamic>? attributes = raw['attributes'] is Map
        ? (raw['attributes'] as Map).map(
            (Object? key, Object? value) => MapEntry<String, dynamic>('$key', value),
          )
        : null;

    if (insert is Map) {
      final Object? image = insert['image'];
      if (image != null) {
        writer.inline('<img src="${_escapeAttribute('$image')}" alt="" />');
      }
      continue;
    }
    if (insert is! String) continue;

    final List<String> parts = insert.split('\n');
    for (int i = 0; i < parts.length; i++) {
      if (parts[i].isNotEmpty) {
        writer.inline(_applyInline(parts[i], attributes));
      }
      if (i < parts.length - 1) {
        writer.flushLine(attributes);
      }
    }
  }
  return writer.finish();
}

String _applyInline(String text, Map<String, dynamic>? attributes) {
  String result = _escapeText(text);
  if (attributes == null) return result;

  if (attributes['code'] == true) result = '<code>$result</code>';
  if (attributes['bold'] == true) result = '<strong>$result</strong>';
  if (attributes['italic'] == true) result = '<em>$result</em>';
  if (attributes['underline'] == true) result = '<u>$result</u>';
  if (attributes['strike'] == true) result = '<s>$result</s>';
  final Object? link = attributes['link'];
  if (link != null && '$link'.trim().isNotEmpty) {
    result = '<a href="${_escapeAttribute('$link')}">$result</a>';
  }
  return result;
}

String _escapeText(String text) => text
    .replaceAll('&', '&amp;')
    .replaceAll('<', '&lt;')
    .replaceAll('>', '&gt;');

String _escapeAttribute(String text) => text
    .replaceAll('&', '&amp;')
    .replaceAll('"', '&quot;')
    .replaceAll('<', '&lt;')
    .replaceAll('>', '&gt;');

class _BlogHtmlWriter {
  final StringBuffer _buffer = StringBuffer();
  final StringBuffer _inline = StringBuffer();
  String? _openList;

  void inline(String html) => _inline.write(html);

  void flushLine(Map<String, dynamic>? attributes) {
    final String content = _inline.toString();
    _inline.clear();

    final Object? list = attributes?['list'];
    final Object? header = attributes?['header'];
    final bool quote = attributes?['blockquote'] == true;
    final bool codeBlock = attributes?['code-block'] == true;

    if (content.trim().isEmpty &&
        list == null &&
        header == null &&
        !quote &&
        !codeBlock) {
      _closeList();
      return;
    }

    if (list != null) {
      final bool ordered = list == 'ordered';
      final String tag = ordered ? 'ol' : 'ul';
      if (_openList != tag) {
        _closeList();
        _buffer.write('<$tag>');
        _openList = tag;
      }
      _buffer.write('<li>$content</li>');
      return;
    }

    _closeList();
    if (header != null) {
      final int level = int.tryParse('$header') ?? 0;
      final int safeLevel = level >= 1 && level <= 6 ? level : 1;
      _buffer.write('<h$safeLevel>$content</h$safeLevel>');
    } else if (quote) {
      _buffer.write('<blockquote>$content</blockquote>');
    } else if (codeBlock) {
      _buffer.write('<pre class="ql-syntax">$content</pre>');
    } else {
      _buffer.write('<p>$content</p>');
    }
  }

  String finish() {
    if (_inline.isNotEmpty) flushLine(null);
    _closeList();
    return _buffer.toString();
  }

  void _closeList() {
    if (_openList == null) return;
    _buffer.write('</$_openList>');
    _openList = null;
  }
}
