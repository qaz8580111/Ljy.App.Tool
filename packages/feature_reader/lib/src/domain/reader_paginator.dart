import 'package:flutter/widgets.dart';

/// 单页切片：`startOffset` 为页首字符在整章文本中的下标，用于恢复进度。
@immutable
class ReaderPageSlice {
  const ReaderPageSlice({
    required this.startOffset,
    required this.endOffset,
    required this.text,
  });

  final int startOffset;
  final int endOffset;
  final String text;
}

/// 分页结果。
@immutable
class ReaderPagination {
  const ReaderPagination({required this.pages, required this.totalChars});

  final List<ReaderPageSlice> pages;
  final int totalChars;

  int get pageCount => pages.length;

  bool get isEmpty => pages.isEmpty;

  /// 字符偏移 → 页码。
  int pageForOffset(int offset) {
    if (pages.isEmpty) return 0;
    for (int i = pages.length - 1; i >= 0; i--) {
      if (pages[i].startOffset <= offset) return i;
    }
    return 0;
  }

  int offsetForPage(int page) {
    if (pages.isEmpty) return 0;
    final int index = page < 0
        ? 0
        : (page >= pages.length ? pages.length - 1 : page);
    return pages[index].startOffset;
  }
}

/// 基于 [TextPainter] 的真实分页：以“当前页首字符”为起点二分寻找最大可容纳长度，
/// 保证翻页后文字不会跨页重复或被截断。
abstract final class ReaderPaginator {
  /// 中文段落首行缩进（两个全角空格）。
  static const String _indent = '\u3000\u3000';
  static const int _maxPages = 3000;

  static ReaderPagination paginate({
    required List<String> paragraphs,
    required TextStyle style,
    required Size size,
    TextScaler textScaler = TextScaler.noScaling,
  }) {
    final String text = paragraphs
        .where((String paragraph) => paragraph.trim().isNotEmpty)
        .map((String paragraph) => '$_indent${paragraph.trim()}')
        .join('\n\n');

    if (text.isEmpty || size.width <= 0 || size.height <= 0) {
      return const ReaderPagination(
        pages: <ReaderPageSlice>[],
        totalChars: 0,
      );
    }

    final List<ReaderPageSlice> pages = <ReaderPageSlice>[];
    int cursor = 0;
    while (cursor < text.length && pages.length < _maxPages) {
      final int end = _findPageEnd(
        text: text,
        start: cursor,
        style: style,
        maxWidth: size.width,
        maxHeight: size.height,
        textScaler: textScaler,
      );
      if (end <= cursor) break;
      pages.add(
        ReaderPageSlice(
          startOffset: cursor,
          endOffset: end,
          text: text.substring(cursor, end).trimRight(),
        ),
      );
      int next = end;
      while (next < text.length && _isLineBreak(text.codeUnitAt(next))) {
        next++;
      }
      cursor = next;
    }

    if (pages.isEmpty) {
      pages.add(
        ReaderPageSlice(
          startOffset: 0,
          endOffset: text.length,
          text: text.trimRight(),
        ),
      );
    }
    return ReaderPagination(pages: pages, totalChars: text.length);
  }

  static int _findPageEnd({
    required String text,
    required int start,
    required TextStyle style,
    required double maxWidth,
    required double maxHeight,
    required TextScaler textScaler,
  }) {
    int low = start + 1;
    int high = text.length;
    int best = start;

    while (low <= high) {
      final int mid = (low + high) >> 1;
      final int safeMid = _safeOffset(text, mid, start);
      final TextPainter painter = _layout(
        text.substring(start, safeMid),
        style,
        maxWidth,
        textScaler,
      );
      final bool fits = painter.height <= maxHeight + 0.5;
      painter.dispose();
      if (fits) {
        best = safeMid;
        low = safeMid + 1;
      } else {
        high = mid - 1;
      }
    }

    if (best <= start && start < text.length) {
      best = _safeOffset(text, start + 1, start);
    }
    return best;
  }

  static TextPainter _layout(
    String text,
    TextStyle style,
    double maxWidth,
    TextScaler textScaler,
  ) {
    return TextPainter(
      text: TextSpan(text: text, style: style),
      textDirection: TextDirection.ltr,
      textScaler: textScaler,
      maxLines: null,
    )..layout(maxWidth: maxWidth);
  }

  /// 避免把代理对（emoji 等）从中间切断。
  static int _safeOffset(String text, int offset, int start) {
    int value = offset < start
        ? start
        : (offset > text.length ? text.length : offset);
    if (value > start && value < text.length) {
      final int unit = text.codeUnitAt(value);
      if (unit >= 0xDC00 && unit <= 0xDFFF) {
        value = value + 1 > text.length ? text.length : value + 1;
      }
    }
    return value;
  }

  static bool _isLineBreak(int unit) => unit == 0x0A || unit == 0x0D;
}
