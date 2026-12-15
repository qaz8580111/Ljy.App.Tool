import '../reader_json.dart';
import 'reader_config.dart';

/// 阅读进度：同时保存章节下标与章节 URL。
///
/// 目录顺序可能变化，恢复时优先按 [chapterUrl] 匹配，找不到再退回下标。
class ReaderProgress {
  const ReaderProgress({
    required this.chapterIndex,
    this.chapterUrl,
    this.pageIndex = 0,
    this.scrollOffset = 0,
    this.mode = ReaderPageMode.slide,
    this.updatedAt,
  });

  final int chapterIndex;
  final String? chapterUrl;
  final int pageIndex;
  final double scrollOffset;
  final ReaderPageMode mode;
  final DateTime? updatedAt;

  factory ReaderProgress.fromJson(Map<String, dynamic> json) {
    return ReaderProgress(
      chapterIndex: readerAsInt(json['chapter_index']),
      chapterUrl: readerAsNullableString(json['chapter_url']),
      pageIndex: readerAsInt(json['page_index']),
      scrollOffset: readerAsDouble(json['scroll_offset']),
      mode: ReaderPageMode.values.firstWhere(
        (ReaderPageMode item) => item.name == '${json['mode']}',
        orElse: () => ReaderPageMode.slide,
      ),
      updatedAt: json['updated_at'] == null
          ? null
          : DateTime.tryParse('${json['updated_at']}'),
    );
  }

  Map<String, dynamic> toJson() => <String, dynamic>{
        'chapter_index': chapterIndex,
        'chapter_url': chapterUrl,
        'page_index': pageIndex,
        'scroll_offset': scrollOffset,
        'mode': mode.name,
        'updated_at': (updatedAt ?? DateTime.now()).toIso8601String(),
      };

  ReaderProgress copyWith({
    int? chapterIndex,
    String? chapterUrl,
    int? pageIndex,
    double? scrollOffset,
    ReaderPageMode? mode,
    DateTime? updatedAt,
  }) {
    return ReaderProgress(
      chapterIndex: chapterIndex ?? this.chapterIndex,
      chapterUrl: chapterUrl ?? this.chapterUrl,
      pageIndex: pageIndex ?? this.pageIndex,
      scrollOffset: scrollOffset ?? this.scrollOffset,
      mode: mode ?? this.mode,
      updatedAt: updatedAt ?? this.updatedAt,
    );
  }
}
