import 'package:business_api/business_api.dart';

import '../blog_exceptions.dart';
import '../blog_json.dart';

/// 博客的七个业务维度，[typeNo] 与深链参数、服务端路由保持一致。
enum BlogModuleKind { article, fastNote, diary, noteType, techType, tagType, fastNoteType }

/// 深链参数 → 模块，未知值返回 null 由页面兜底。
BlogModuleKind? blogModuleFromTypeNo(int typeNo) {
  return switch (typeNo) {
    1 => BlogModuleKind.article,
    2 => BlogModuleKind.fastNote,
    3 => BlogModuleKind.diary,
    11 => BlogModuleKind.noteType,
    12 => BlogModuleKind.techType,
    13 => BlogModuleKind.tagType,
    14 => BlogModuleKind.fastNoteType,
    _ => null,
  };
}

extension BlogModuleKindX on BlogModuleKind {
  int get typeNo => switch (this) {
        BlogModuleKind.article => 1,
        BlogModuleKind.fastNote => 2,
        BlogModuleKind.diary => 3,
        BlogModuleKind.noteType => 11,
        BlogModuleKind.techType => 12,
        BlogModuleKind.tagType => 13,
        BlogModuleKind.fastNoteType => 14,
      };

  /// 博文有分类 / 技术 / 标签三个维度，随笔与日志只有分类。
  bool get isArticle => this == BlogModuleKind.article;

  bool get isNote => this == BlogModuleKind.fastNote || this == BlogModuleKind.diary;

  bool get isContent => isArticle || isNote;

  bool get isType => !isContent;

  String get label => switch (this) {
        BlogModuleKind.article => '博文',
        BlogModuleKind.fastNote => '随笔',
        BlogModuleKind.diary => '日志',
        BlogModuleKind.noteType => '博文分类',
        BlogModuleKind.techType => '技术类型',
        BlogModuleKind.tagType => '标签',
        BlogModuleKind.fastNoteType => '随笔分类',
      };

  /// 列表接口：POST，返回 `{Total, Pages, PageSize, Rows}`。
  String get listPath => '$resourcePath/List';

  /// 下拉选项接口：POST，返回数组。
  String get allPath => '$resourcePath/AllList';

  /// 详情 / 保存 / 删除共用的资源路径（GET / POST / PUT / DELETE）。
  String get resourcePath {
    final (String key, String value) = switch (this) {
      BlogModuleKind.article => (
        'BLOG_ARTICLE_API_PREFIX',
        const String.fromEnvironment('BLOG_ARTICLE_API_PREFIX'),
      ),
      BlogModuleKind.fastNote => (
        'BLOG_FAST_NOTE_API_PREFIX',
        const String.fromEnvironment('BLOG_FAST_NOTE_API_PREFIX'),
      ),
      BlogModuleKind.diary => (
        'BLOG_DIARY_API_PREFIX',
        const String.fromEnvironment('BLOG_DIARY_API_PREFIX'),
      ),
      BlogModuleKind.noteType => (
        'BLOG_NOTE_TYPE_API_PREFIX',
        const String.fromEnvironment('BLOG_NOTE_TYPE_API_PREFIX'),
      ),
      BlogModuleKind.techType => (
        'BLOG_TECH_TYPE_API_PREFIX',
        const String.fromEnvironment('BLOG_TECH_TYPE_API_PREFIX'),
      ),
      BlogModuleKind.tagType => (
        'BLOG_TAG_TYPE_API_PREFIX',
        const String.fromEnvironment('BLOG_TAG_TYPE_API_PREFIX'),
      ),
      BlogModuleKind.fastNoteType => (
        'BLOG_FAST_NOTE_TYPE_API_PREFIX',
        const String.fromEnvironment('BLOG_FAST_NOTE_TYPE_API_PREFIX'),
      ),
    };
    return requireApiRoutePrefix(key, value, BlogNetworkException.new);
  }

  /// 主键字段：内容表为 ID，分类四个表各不相同。
  String get idKey => switch (this) {
        BlogModuleKind.article ||
        BlogModuleKind.fastNote ||
        BlogModuleKind.diary =>
          'ID',
        BlogModuleKind.noteType || BlogModuleKind.fastNoteType => 'TypeId',
        BlogModuleKind.techType => 'TechId',
        BlogModuleKind.tagType => 'TagId',
      };

  /// 分类名称在「保存」接口里的历史字段名，读取统一用 `Name`。
  String get nameSaveKey => switch (this) {
        BlogModuleKind.noteType => 'NoteName',
        BlogModuleKind.techType => 'TechName',
        BlogModuleKind.tagType => 'TagName',
        BlogModuleKind.fastNoteType => 'FastNoteTypeName',
        _ => 'Title',
      };

  String get newLabel => switch (this) {
        BlogModuleKind.article => '新建博文',
        BlogModuleKind.fastNote => '写随笔',
        BlogModuleKind.diary => '写日志',
        BlogModuleKind.noteType => '新建博文分类',
        BlogModuleKind.techType => '新建技术类型',
        BlogModuleKind.tagType => '新建标签',
        BlogModuleKind.fastNoteType => '新建随笔分类',
      };
}

/// 分页结果。
class BlogPaged {
  const BlogPaged({
    this.total = 0,
    this.pages = 0,
    this.rows = const <BlogListItem>[],
  });

  factory BlogPaged.fromJson(BlogModuleKind kind, Map<String, dynamic> json) {
    return BlogPaged(
      total: blogAsInt(json['Total']),
      pages: blogAsInt(json['Pages']),
      rows: <BlogListItem>[
        for (final Map<String, dynamic> row in blogAsMapList(json['Rows']))
          BlogListItem.fromJson(kind, row),
      ],
    );
  }

  final int total;
  final int pages;
  final List<BlogListItem> rows;
}

/// 列表行：内容与分类共用，避免为四种分类各写一套卡片。
class BlogListItem {
  const BlogListItem({
    required this.id,
    required this.title,
    this.subtitle = '',
    this.time = '',
  });

  factory BlogListItem.fromJson(BlogModuleKind kind, Map<String, dynamic> json) {
    // 分类表同时存在 ID（自增主键）与 TypeId/TechId/TagId（业务字段）：
    // 详情 / 保存 / 删除统一按 ID 定位记录，下拉选项才用业务字段匹配内容。
    final int id = kind.isType
        ? blogAsInt(json['ID']) > 0
            ? blogAsInt(json['ID'])
            : blogAsInt(json[kind.idKey])
        : blogAsInt(json[kind.idKey]);
    if (kind.isType) {
      return BlogListItem(
        id: id,
        title: _firstNonEmpty(<String>[
          blogAsString(json['Name']),
          blogAsString(json[kind.nameSaveKey]),
        ]),
        subtitle: blogAsString(json['Remark']),
      );
    }
    final String meta = <String>[
      blogAsString(json['TypeStr']),
      blogAsString(json['TechStr']),
      blogAsString(json['TagStr']),
    ].where((String item) => item.trim().isNotEmpty).join(' · ');
    return BlogListItem(
      id: id,
      title: blogAsString(json['Title']),
      subtitle: meta,
      time: blogAsString(json['CreateTime']),
    );
  }

  final int id;
  final String title;
  final String subtitle;
  final String time;
}

/// 详情：博文与随笔 / 日志统一成只读展示模型。
class BlogArticleDetail {
  const BlogArticleDetail({
    required this.id,
    required this.title,
    required this.contentHtml,
    this.pros = '',
    this.typeId = 0,
    this.typeName = '',
    this.techId = 0,
    this.techName = '',
    this.tagIds = const <int>[],
    this.tagName = '',
    this.status = 0,
    this.isDraft = false,
    this.createTime = '',
    this.updateTime = '',
  });

  factory BlogArticleDetail.fromBlog(Map<String, dynamic> json) {
    return BlogArticleDetail(
      id: blogAsInt(json['ID']),
      title: blogAsString(json['Title']),
      contentHtml: blogAsString(json['Content']),
      pros: blogAsString(json['Pros']),
      typeId: blogAsInt(json['TypeId']),
      typeName: blogAsString(json['TypeName']),
      techId: blogAsInt(json['TechId']),
      techName: blogAsString(json['TechName']),
      tagIds: blogAsIntList(json['TagIdList']),
      tagName: blogAsString(json['TagName']),
      status: blogAsInt(json['Status']),
      isDraft: blogAsBool(json['IsDraft']),
      createTime: blogAsString(json['CreateTime']),
      updateTime: blogAsString(json['UpdateTime']),
    );
  }

  factory BlogArticleDetail.fromNote(Map<String, dynamic> json) {
    return BlogArticleDetail(
      id: blogAsInt(json['ID']),
      title: blogAsString(json['Title']),
      contentHtml: blogAsString(json['Content']),
      // 随笔详情可能用 FastNoteTypeId / NoteTypeId 表示所属分类，逐个兜底。
      typeId: _firstPositive(<Object?>[
        json['TypeId'],
        json['FastNoteTypeId'],
        json['NoteTypeId'],
      ]),
      createTime: blogAsString(json['CreateTime']),
      updateTime: blogAsString(json['UpdateTime']),
    );
  }

  final int id;
  final String title;

  /// 服务端存的是 Quill 生成的 HTML 片段。
  final String contentHtml;
  final String pros;
  final int typeId;
  final String typeName;
  final int techId;
  final String techName;
  final List<int> tagIds;
  final String tagName;

  /// 服务端既有数据为 0（正常展示），编辑时原样回传避免状态被改写。
  final int status;

  /// 草稿标记：编辑时原样回传，避免保存后被改成正式发布。
  final bool isDraft;
  final String createTime;
  final String updateTime;

  bool get hasContent => contentHtml.trim().isNotEmpty;
}

/// 分类详情。
class BlogTypeDetail {
  const BlogTypeDetail({
    required this.id,
    required this.name,
    this.remark = '',
  });

  factory BlogTypeDetail.fromJson(BlogModuleKind kind, Map<String, dynamic> json) {
    final int rawId = blogAsInt(json['ID']);
    return BlogTypeDetail(
      id: rawId > 0 ? rawId : blogAsInt(json[kind.idKey]),
      name: _firstNonEmpty(<String>[
        blogAsString(json['Name']),
        blogAsString(json[kind.nameSaveKey]),
      ]),
      remark: blogAsString(json['Remark']),
    );
  }

  final int id;
  final String name;
  final String remark;
}

/// 下拉选项（分类 / 技术 / 标签 / 随笔分类）。
class BlogTypeOption {
  const BlogTypeOption({required this.id, required this.name});

  factory BlogTypeOption.fromJson(BlogModuleKind kind, Map<String, dynamic> json) {
    // 下拉选项必须用业务字段（TypeId/TechId/TagId）：它与内容详情的 TypeId 对应，
    // 用 ID 会导致编辑时反显匹配不上。
    final int typeId = blogAsInt(json[kind.idKey]);
    return BlogTypeOption(
      id: typeId > 0 ? typeId : blogAsInt(json['ID']),
      name: _firstNonEmpty(<String>[
        blogAsString(json['Name']),
        blogAsString(json[kind.nameSaveKey]),
      ]),
    );
  }

  final int id;
  final String name;
}

String _firstNonEmpty(List<String> candidates) {
  for (final String item in candidates) {
    if (item.trim().isNotEmpty) return item;
  }
  return '';
}

int _firstPositive(List<Object?> candidates) {
  for (final Object? item in candidates) {
    final int value = blogAsInt(item);
    if (value > 0) return value;
  }
  return 0;
}
