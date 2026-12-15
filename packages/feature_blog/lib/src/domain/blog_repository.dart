import '../data/blog_api.dart';
import '../data/models/blog_models.dart';

/// 领域层：对表现层隐藏接口细节，统一「内容 / 分类」两类读取入口。
class BlogRepository {
  BlogRepository({required this.api});

  final BlogApi api;

  Future<BlogPaged> fetchPage(
    BlogModuleKind kind, {
    int pageIndex = 1,
    int pageSize = 10,
    String title = '',
  }) =>
      api.fetchPage(kind, pageIndex: pageIndex, pageSize: pageSize, title: title);

  /// 内容详情：博文与随笔 / 日志共用只读展示模型。
  Future<BlogArticleDetail> fetchDetail(BlogModuleKind kind, int id) {
    if (!kind.isContent) {
      throw ArgumentError.value(kind, 'kind', '仅内容类型支持详情');
    }
    return kind.isArticle ? api.fetchBlog(id) : api.fetchNote(kind, id);
  }

  Future<BlogTypeDetail> fetchType(BlogModuleKind kind, int id) {
    if (!kind.isType) {
      throw ArgumentError.value(kind, 'kind', '仅分类类型支持详情');
    }
    return api.fetchType(kind, id);
  }

  Future<List<BlogTypeOption>> fetchTypeOptions(BlogModuleKind kind) =>
      api.fetchTypeOptions(kind);

  Future<void> saveBlog({
    int? id,
    required String title,
    required String pros,
    required String contentHtml,
    required int typeId,
    required int techId,
    required List<int> tagIds,
    int status = 0,
    bool isDraft = false,
    String createTime = '',
    String? token,
  }) =>
      api.saveBlog(
        id: id,
        title: title,
        pros: pros,
        contentHtml: contentHtml,
        typeId: typeId,
        techId: techId,
        tagIds: tagIds,
        status: status,
        isDraft: isDraft,
        createTime: createTime,
        token: token,
      );

  Future<void> saveNote({
    required BlogModuleKind kind,
    int? id,
    required String title,
    required String contentHtml,
    required int typeId,
    String createTime = '',
    String? token,
  }) =>
      api.saveNote(
        kind: kind,
        id: id,
        title: title,
        contentHtml: contentHtml,
        typeId: typeId,
        createTime: createTime,
        token: token,
      );

  Future<void> saveType({
    required BlogModuleKind kind,
    int? id,
    required String name,
    required String remark,
    String? token,
  }) =>
      api.saveType(
        kind: kind,
        id: id,
        name: name,
        remark: remark,
        token: token,
      );

  Future<void> deleteEntry(BlogModuleKind kind, int id, {String? token}) =>
      api.deleteEntry(kind, id, token: token);
}
