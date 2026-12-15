import '../soft_exam_json.dart';

/// 知识点章节（教材目录），数据量小，整体返回不分页。
class SeKnowledgeChapter {
  const SeKnowledgeChapter({
    required this.chapterNo,
    required this.chapterName,
    this.pointCount = 0,
  });

  factory SeKnowledgeChapter.fromJson(Map<String, dynamic> json) =>
      SeKnowledgeChapter(
        // 章节号是字符串（如 `07`），不能按 int 解析，否则丢失前导 0。
        chapterNo: seAsString(json['ChapterNo']),
        chapterName: seAsString(json['ChapterName']),
        pointCount: seAsInt(json['PointCount']),
      );

  final String chapterNo;
  final String chapterName;
  final int pointCount;
}

/// 知识点详情；随机接口的 `Item` 与详情接口的 `Data` 结构一致。
class SeKnowledgePoint {
  const SeKnowledgePoint({
    required this.id,
    required this.subjectCode,
    required this.subjectName,
    required this.chapterNo,
    required this.chapterName,
    required this.pointType,
    required this.pointTypeName,
    required this.title,
    required this.content,
    this.sectionName,
    this.moduleCode,
    this.moduleName,
    this.keywords,
    this.sortNo = 0,
  });

  factory SeKnowledgePoint.fromJson(Map<String, dynamic> json) =>
      SeKnowledgePoint(
        id: seAsInt(json['Id']),
        subjectCode: seAsString(json['SubjectCode']),
        subjectName: seAsString(json['SubjectName']),
        chapterNo: seAsString(json['ChapterNo']),
        chapterName: seAsString(json['ChapterName']),
        sectionName: seAsNullableString(json['SectionName']),
        moduleCode: seAsNullableString(json['ModuleCode']),
        moduleName: seAsNullableString(json['ModuleName']),
        pointType: seAsInt(json['PointType']),
        pointTypeName: seAsString(json['PointTypeName']),
        title: seAsString(json['Title']),
        content: seAsString(json['Content']),
        keywords: seAsNullableString(json['Keywords']),
        sortNo: seAsInt(json['SortNo']),
      );

  final int id;
  final String subjectCode;
  final String subjectName;
  final String chapterNo;
  final String chapterName;
  final String? sectionName;
  final String? moduleCode;
  final String? moduleName;
  final int pointType;
  final String pointTypeName;
  final String title;
  final String content;
  final String? keywords;
  final int sortNo;

  List<String> get keywordList => seSplitTags(keywords);

  /// 类型兜底：服务端未下发 `PointTypeName` 时按枚举翻译。
  String get typeLabel {
    if (pointTypeName.isNotEmpty) return pointTypeName;
    return switch (pointType) {
      1 => '考点',
      2 => '易错点',
      3 => '解题技巧',
      _ => '知识点',
    };
  }

  /// 章节展示串，如 `12 软件架构设计`。
  String get chapterLabel =>
      chapterNo.isEmpty ? chapterName : '$chapterNo $chapterName';
}

/// 随机知识点结果：`Seed + Index` 是无状态翻页游标，必须原样回传。
class SeKnowledgePointRandomResult {
  const SeKnowledgePointRandomResult({
    required this.seed,
    required this.index,
    required this.total,
    required this.hasPrev,
    required this.hasNext,
    this.item,
  });

  factory SeKnowledgePointRandomResult.fromJson(Map<String, dynamic> json) =>
      SeKnowledgePointRandomResult(
        seed: seAsInt(json['Seed']),
        index: seAsInt(json['Index']),
        total: seAsInt(json['Total']),
        hasPrev: seAsBool(json['HasPrev']),
        hasNext: seAsBool(json['HasNext']),
        item: switch (seAsMap(json['Item'])) {
          final Map<String, dynamic> raw => SeKnowledgePoint.fromJson(raw),
          _ => null,
        },
      );

  final int seed;
  final int index;
  final int total;
  final bool hasPrev;
  final bool hasNext;
  final SeKnowledgePoint? item;
}
