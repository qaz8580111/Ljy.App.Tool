import '../reader_json.dart';

/// 目录项：`GET GetBookChapters` 的 `Chapters` 数组元素。
///
/// 服务端章节唯一标识是 [chapterUrl]（字符串），[chapterIndex] 仅为列表下标。
class ReaderChapter {
  const ReaderChapter({
    required this.chapterIndex,
    required this.chapterName,
    required this.chapterUrl,
  });

  final int chapterIndex;
  final String chapterName;
  final String chapterUrl;

  factory ReaderChapter.fromJson(Map<String, dynamic> json, int index) {
    return ReaderChapter(
      chapterIndex: index,
      chapterName: readerAsString(
        json['Title'] ?? json['title'] ?? json['ChapterTitle'],
        fallback: '第 ${index + 1} 章',
      ),
      chapterUrl: readerAsString(
        json['Url'] ?? json['url'] ?? json['ChapterUrl'],
      ),
    );
  }
}

/// 目录结果：章节列表 + 服务端记录的最后阅读章节。
class ReaderChaptersResult {
  const ReaderChaptersResult({
    required this.chapters,
    this.readChapterUrl,
  });

  final List<ReaderChapter> chapters;
  final String? readChapterUrl;
}

/// 章节正文：`GET GetChapterContent` 的 `Data`。
class ReaderChapterContent {
  const ReaderChapterContent({
    required this.bookId,
    required this.chapterIndex,
    required this.chapterUrl,
    required this.chapterName,
    required this.paragraphs,
    required this.rawText,
  });

  final String bookId;
  final int chapterIndex;
  final String chapterUrl;
  final String chapterName;
  final List<String> paragraphs;
  final String rawText;

  String get fullText => paragraphs.join('\n\n');

  int get wordCount =>
      rawText.replaceAll(RegExp(r'\s'), '').length;

  Map<String, dynamic> toJson() => <String, dynamic>{
        'book_id': bookId,
        'chapter_index': chapterIndex,
        'chapter_url': chapterUrl,
        'chapter_name': chapterName,
        'paragraphs': paragraphs,
        'raw_text': rawText,
      };

  factory ReaderChapterContent.fromJson(Map<String, dynamic> json) {
    final List<String> paragraphs = (json['paragraphs'] as List<dynamic>? ??
            const <dynamic>[])
        .map((dynamic item) => '$item')
        .toList(growable: false);
    return ReaderChapterContent(
      bookId: readerAsString(json['book_id']),
      chapterIndex: readerAsInt(json['chapter_index']),
      chapterUrl: readerAsString(json['chapter_url']),
      chapterName: readerAsString(json['chapter_name']),
      paragraphs: paragraphs,
      rawText: readerAsString(json['raw_text']),
    );
  }
}
