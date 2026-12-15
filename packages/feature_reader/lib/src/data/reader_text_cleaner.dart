/// 正文清洗：把接口返回的富文本转成可阅读的纯文本段落。
///
/// 规则来自规格 M4「正文清洗与展示」：
/// 去 `---`、去 `#` 标题标记、去 `**`、去图片、链接保留文字、`<br/>` 转段落。
abstract final class ReaderTextCleaner {
  static List<String> toParagraphs(String raw) {
    if (raw.trim().isEmpty) return const <String>[];

    String text = raw
        .replaceAll('\r\n', '\n')
        .replaceAll('\r', '\n')
        .replaceAll(RegExp(r'<br\s*/?>', caseSensitive: false), '\n');

    // 图片整体删除，链接只保留文字。
    text = text.replaceAll(RegExp(r'!\[[^\]]*\]\([^)]*\)'), '');
    text = text.replaceAllMapped(
      RegExp(r'\[([^\]]*)\]\([^)]*\)'),
      (Match match) => match.group(1) ?? '',
    );
    // 残留 HTML 标签。
    text = text.replaceAll(RegExp(r'<[^>]+>'), '');

    final List<String> paragraphs = <String>[];
    for (final String line in text.split('\n')) {
      String paragraph = line.trim();
      if (paragraph.isEmpty) continue;
      if (RegExp(r'^-{3,}$').hasMatch(paragraph)) continue;
      paragraph = paragraph.replaceAll(RegExp(r'^#{1,6}\s*'), '');
      paragraph = paragraph.replaceAll('**', '');
      paragraph = paragraph.replaceAll('`', '');
      paragraph = paragraph.trim();
      if (paragraph.isEmpty) continue;
      paragraphs.add(paragraph);
    }
    return paragraphs;
  }
}
