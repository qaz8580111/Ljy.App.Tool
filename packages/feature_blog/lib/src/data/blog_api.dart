import 'models/blog_models.dart';

/// 博客服务端契约：页面只依赖本接口，便于替换实现或做离线假数据。
abstract interface class BlogApi {
  /// 分页列表，[title] 非空时按标题过滤。
  Future<BlogPaged> fetchPage(
    BlogModuleKind kind, {
    int pageIndex = 1,
    int pageSize = 10,
    String title = '',
  });

  /// 博文详情（分类 / 技术 / 标签维度完整）。
  Future<BlogArticleDetail> fetchBlog(int id);

  /// 随笔 / 日志详情。
  Future<BlogArticleDetail> fetchNote(BlogModuleKind kind, int id);

  /// 分类详情。
  Future<BlogTypeDetail> fetchType(BlogModuleKind kind, int id);

  /// 分类 / 技术 / 标签下拉选项。
  Future<List<BlogTypeOption>> fetchTypeOptions(BlogModuleKind kind);

  /// 新增或更新博文，[id] 为空表示新增。
  ///
  /// [createTime] / [updateTime] 传详情原值，避免服务端整行更新时把时间清空。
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
  });

  /// 新增或更新随笔 / 日志。
  Future<void> saveNote({
    required BlogModuleKind kind,
    int? id,
    required String title,
    required String contentHtml,
    required int typeId,
    String createTime = '',
    String? token,
  });

  /// 新增或更新分类。
  Future<void> saveType({
    required BlogModuleKind kind,
    int? id,
    required String name,
    required String remark,
    String? token,
  });

  /// 删除内容或分类。
  Future<void> deleteEntry(
    BlogModuleKind kind,
    int id, {
    String? token,
  });
}
