import 'blog_api.dart';
import 'blog_api_client.dart';
import 'blog_exceptions.dart';
import 'blog_json.dart';
import 'models/blog_models.dart';

/// 基于 [BlogApiClient] 的真实实现。
class BlogApiImpl implements BlogApi {
  BlogApiImpl({BlogApiClient? client}) : _client = client ?? BlogApiClient();

  final BlogApiClient _client;

  @override
  Future<BlogPaged> fetchPage(
    BlogModuleKind kind, {
    int pageIndex = 1,
    int pageSize = 10,
    String title = '',
  }) async {
    final Object? data = await _client.post(
      kind.listPath,
      body: <String, Object>{
        'ID': 0,
        'IdStr': '',
        'Title': title,
        'Type1': 0,
        'Type2': 0,
        'State': 0,
        'PageSize': pageSize,
        'PageIndex': pageIndex,
      },
    );
    final Map<String, dynamic>? map = blogAsMap(data);
    if (map == null) throw const BlogParseException();
    return BlogPaged.fromJson(kind, map);
  }

  @override
  Future<BlogArticleDetail> fetchBlog(int id) async {
    final Object? data = await _client.get(
      BlogModuleKind.article.resourcePath,
      query: <String, String>{'id': '$id'},
    );
    final Map<String, dynamic>? map = blogAsMap(data);
    if (map == null) throw const BlogParseException('内容不存在或已删除');
    return BlogArticleDetail.fromBlog(map);
  }

  @override
  Future<BlogArticleDetail> fetchNote(BlogModuleKind kind, int id) async {
    final Object? data = await _client.get(
      kind.resourcePath,
      query: <String, String>{'id': '$id'},
    );
    final Map<String, dynamic>? map = blogAsMap(data);
    if (map == null) throw const BlogParseException('内容不存在或已删除');
    return BlogArticleDetail.fromNote(map);
  }

  @override
  Future<BlogTypeDetail> fetchType(BlogModuleKind kind, int id) async {
    final Object? data = await _client.get(
      kind.resourcePath,
      query: <String, String>{'id': '$id'},
    );
    final Map<String, dynamic>? map = blogAsMap(data);
    if (map == null) throw const BlogParseException('分类不存在或已删除');
    return BlogTypeDetail.fromJson(kind, map);
  }

  @override
  Future<List<BlogTypeOption>> fetchTypeOptions(BlogModuleKind kind) async {
    final Object? data = await _client.post(
      kind.allPath,
      body: <String, Object>{
        'ID': 0,
        'IdStr': '',
        'Title': '',
        'Type1': 0,
        'Type2': 0,
        'State': 0,
        'PageSize': 100,
        'PageIndex': 1,
      },
    );
    return <BlogTypeOption>[
      for (final Map<String, dynamic> row in blogAsMapList(data))
        if (BlogTypeOption.fromJson(kind, row) case final BlogTypeOption option
            when option.id > 0)
          option,
    ];
  }

  @override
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
  }) async {
    final Map<String, Object> body = <String, Object>{
      'ID': id ?? 0,
      'Title': title,
      'Pros': pros,
      'Content': contentHtml,
      'TypeId': typeId,
      'TechId': techId,
      'TagIdList': tagIds,
      'TagIds': tagIds,
      'Status': status,
      'IsDraft': isDraft,
      if (createTime.isNotEmpty) 'CreateTime': createTime,
    };
    if (id == null || id <= 0) {
      await _client.post(BlogModuleKind.article.resourcePath, body: body, token: token);
    } else {
      await _client.put(BlogModuleKind.article.resourcePath, body: body, token: token);
    }
  }

  @override
  Future<void> saveNote({
    required BlogModuleKind kind,
    int? id,
    required String title,
    required String contentHtml,
    required int typeId,
    String createTime = '',
    String? token,
  }) async {
    final Map<String, Object> body = <String, Object>{
      'ID': id ?? 0,
      'Title': title,
      'Content': contentHtml,
      'TypeId': typeId,
      // 随笔 / 日记共用一套模型，NoteType 区分归属，编辑时原样回传。
      'NoteType': kind == BlogModuleKind.fastNote ? 0 : 1,
      if (createTime.isNotEmpty) 'CreateTime': createTime,
    };
    // 随笔保存需要带上 NoteType=0 查询参数，日志不需要。
    final Map<String, String>? query = kind == BlogModuleKind.fastNote
        ? const <String, String>{'NoteType': '0'}
        : null;
    if (id == null || id <= 0) {
      await _client.post(kind.resourcePath, query: query, body: body, token: token);
    } else {
      await _client.put(kind.resourcePath, query: query, body: body, token: token);
    }
  }

  @override
  Future<void> saveType({
    required BlogModuleKind kind,
    int? id,
    required String name,
    required String remark,
    String? token,
  }) async {
    // 与原小程序一致：定位记录用 ID（不是 TypeId/TechId/TagId），
    // 状态固定 1；名称读取统一是 Name，但保存接口历史字段名各不相同，两者同时提交。
    final Map<String, Object> body = <String, Object>{
      'ID': id ?? 0,
      'Name': name,
      kind.nameSaveKey: name,
      'Remark': remark,
      'Status': 1,
    };
    if (id == null || id <= 0) {
      await _client.post(kind.resourcePath, body: body, token: token);
    } else {
      await _client.put(kind.resourcePath, body: body, token: token);
    }
  }

  @override
  Future<void> deleteEntry(
    BlogModuleKind kind,
    int id, {
    String? token,
  }) async {
    final Map<String, String> query = <String, String>{'id': '$id'};
    if (kind == BlogModuleKind.fastNote) {
      query['NoteType'] = '0';
    }
    await _client.delete(
      kind.resourcePath,
      query: query,
      body: const <String, Object>{},
      token: token,
    );
  }
}
