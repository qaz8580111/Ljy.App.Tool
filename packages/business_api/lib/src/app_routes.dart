/// 全局 URL 契约：跨模块跳转的唯一合法方式。
///
/// 这里是 App 的“公开深链协议”，宿主路由表与业务模块都必须以此为准。
/// 新增业务时先在这里登记 URL，再在模块内实现页面，最后在
/// `lib/app/bootstrap.dart` 的 modules 列表注册模块实例。
abstract final class AppRoutes {
  /// 工作台（宿主首页），唯一由宿主实现的页面。
  static const String workspace = '/';

  /// 登录页（宿主提供，本地模拟登录）。
  static const String login = '/login';

  /// 小说阅读：模块根路径即书架。
  static const String reader = '/reader';

  /// 书架内搜索。
  static const String readerSearch = '$reader/search';

  /// 阅读器深链模式（含参数占位符）。
  static const String readerBookPattern = '$reader/book/:bookId';

  /// 模块内相对路径：宿主会拼上模块前缀，得到 [readerBookPattern]。
  static const String readerBookRelative = '/book/:bookId';

  /// 构造阅读器深链，[readChapter] 为可选的起始章节下标。
  static String readerBook(String bookId, {int? readChapter}) {
    final String path = '$reader/book/${Uri.encodeComponent(bookId)}';
    return readChapter == null ? path : '$path?readChapter=$readChapter';
  }

  /// 日常考勤：模块根路径即查询页（考勤记录 / 工作流 / 加班统计）。
  static const String attendance = '/attendance';

  /// 个人博客：模块根路径即博客中心。
  static const String blog = '/blog';

  /// 内容列表，`:type` 取值 1 博文 / 2 随笔 / 3 日志。
  static const String blogListPattern = '$blog/list/:type';

  /// 模块内相对路径，宿主拼接模块前缀后得到 [blogListPattern]。
  static const String blogListRelative = '/list/:type';

  /// 内容详情（只读渲染），`:id` 为内容主键。
  static const String blogDetailPattern = '$blog/detail/:type/:id';

  /// 模块内相对路径，宿主拼接模块前缀后得到 [blogDetailPattern]。
  static const String blogDetailRelative = '/detail/:type/:id';

  /// 博文编辑（独立富文本编辑页）。
  static const String blogEditRelative = '/edit/article';

  /// 随笔 / 日志编辑。
  static const String blogNoteEditRelative = '/edit/note';

  /// 分类编辑（博文分类 / 技术分类 / 标签 / 随笔分类）。
  static const String blogTypeEditRelative = '/edit/type';

  /// 构造内容列表深链。
  static String blogList(int type) => '$blog/list/$type';

  /// 构造内容详情深链。
  static String blogDetail(int type, int id) => '$blog/detail/$type/$id';

  /// 构造博文编辑深链，[id] 为空表示新增。
  static String blogEdit({int? id}) =>
      id == null ? '$blog/edit/article' : '$blog/edit/article?id=$id';

  /// 构造随笔 / 日志编辑深链，[id] 为空表示新增。
  static String blogNoteEdit(int type, {int? id}) {
    final String base = '$blog/edit/note?type=$type';
    return id == null ? base : '$base&id=$id';
  }

  /// 构造分类编辑深链，[id] 为空表示新增。
  static String blogTypeEdit(int type, {int? id}) {
    final String base = '$blog/edit/type?type=$type';
    return id == null ? base : '$base&id=$id';
  }

  /// 文件业务：模块根路径即文件列表。
  static const String files = '/files';

  /// 模块内相对路径，`:id` 为文件主键。
  static const String fileDetailRelative = '/detail/:id';

  /// 构造文件详情深链。
  static String fileDetailPath(String id) =>
      '$files/detail/${Uri.encodeComponent(id)}';

  /// 理财记账：模块根路径即账单首页。
  static const String ledger = '/ledger';

  /// 账单详情，`:id` 为记录主键。
  static const String ledgerDetailPattern = '$ledger/detail/:id';

  /// 模块内相对路径，宿主拼接模块前缀后得到 [ledgerDetailPattern]。
  static const String ledgerDetailRelative = '/detail/:id';

  /// 记一笔 / 编辑账单，新增不带参数，编辑带 `?id=`。
  static const String ledgerEdit = '$ledger/edit';

  /// 模块内相对路径，宿主拼接模块前缀后得到 [ledgerEdit]。
  static const String ledgerEditRelative = '/edit';

  /// 统计图表。
  static const String ledgerChart = '$ledger/chart';

  /// 模块内相对路径，宿主拼接模块前缀后得到 [ledgerChart]。
  static const String ledgerChartRelative = '/chart';

  /// 构造账单详情深链。
  static String ledgerDetail(int id) => '$ledger/detail/$id';

  /// 构造记账深链，[id] 为空表示新增。
  static String ledgerEditor({int? id}) =>
      id == null ? ledgerEdit : '$ledgerEdit?id=$id';

  /// 纪念日：纯本地计算，单页无子路由。
  static const String anniversary = '/anniversary';

  /// 房贷计算：单页工具型业务，无子路由。
  static const String mortgage = '/mortgage';

  /// 软考：模块根路径即科目选择页。
  static const String softExam = '/soft-exam';

  /// 油价：单页工具型业务，无子路由。
  static const String oil = '/oil';

  /// 直播：模块根路径即聚合站输入与场次抓取页。
  static const String live = '/live';

  /// 线路聚合页，query 携带 `matchUrl` 与可选 `title`。
  static const String liveSourcesPattern = '$live/sources';
  static const String liveSourcesRelative = '/sources';

  /// 手动捕获页（网页内点击播放自动嗅探），query 同线路聚合页。
  static const String liveSnifferPattern = '$live/sniffer';
  static const String liveSnifferRelative = '/sniffer';

  /// 极简播放页，query 携带 `index`（当前线路下标），线路列表由模块内会话态传递。
  static const String livePlayerPattern = '$live/player';
  static const String livePlayerRelative = '/player';

  /// 构造线路聚合深链。
  static String liveSources({required String matchUrl, String title = ''}) {
    final StringBuffer buffer = StringBuffer('$live/sources?matchUrl=')
      ..write(Uri.encodeQueryComponent(matchUrl));
    if (title.isNotEmpty) {
      buffer.write('&title=${Uri.encodeQueryComponent(title)}');
    }
    return buffer.toString();
  }

  /// 构造手动捕获深链。
  static String liveSniffer({required String matchUrl, String title = ''}) {
    final StringBuffer buffer = StringBuffer('$live/sniffer?matchUrl=')
      ..write(Uri.encodeQueryComponent(matchUrl));
    if (title.isNotEmpty) {
      buffer.write('&title=${Uri.encodeQueryComponent(title)}');
    }
    return buffer.toString();
  }

  /// 构造播放深链。
  static String livePlayer({int index = 0}) => '$live/player?index=$index';

  /// 客观题 / 案例 / 模块 / 错题重温练习页。
  static const String softExamPracticePattern = '$softExam/practice';
  static const String softExamPracticeRelative = '/practice';

  /// 模拟考试页，query 携带 `subjectCode` / `resume`。
  static const String softExamMockExamPattern = '$softExam/mock-exam';
  static const String softExamMockExamRelative = '/mock-exam';

  /// 论文练习 / 编辑页，query 携带 `subjectCode` 或 `id`。
  static const String softExamEssayPattern = '$softExam/essay';
  static const String softExamEssayRelative = '/essay';

  /// 模拟考试成绩页，query 携带 `batchNo`。
  static const String softExamExamResultPattern = '$softExam/exam-result';
  static const String softExamExamResultRelative = '/exam-result';

  /// 错题本，query 可选 `subjectCode` / `subjectName`。
  static const String softExamWrongBookPattern = '$softExam/wrong-book';
  static const String softExamWrongBookRelative = '/wrong-book';

  /// 论文记录列表。
  static const String softExamEssaysPattern = '$softExam/essays';
  static const String softExamEssaysRelative = '/essays';

  /// 论文详情，query 携带 `id`。
  static const String softExamEssayDetailPattern = '$softExam/essay-detail';
  static const String softExamEssayDetailRelative = '/essay-detail';

  /// 知识点章节列表，query 携带 `subjectCode` / `subjectName`。
  static const String softExamKnowledgeChaptersPattern =
      '$softExam/knowledge-chapters';
  static const String softExamKnowledgeChaptersRelative = '/knowledge-chapters';

  /// 知识点随机阅读页，query 携带 `subjectCode`，可选 `chapterName`。
  static const String softExamKnowledgePattern = '$softExam/knowledge';
  static const String softExamKnowledgeRelative = '/knowledge';

  /// 构造练习深链；[moduleCode] 仅模块练习需要。
  static String softExamPractice({
    required String subjectCode,
    required int mode,
    String? subjectName,
    String? moduleCode,
    int? count,
  }) {
    final StringBuffer buffer = StringBuffer('$softExam/practice?subjectCode=')
      ..write(Uri.encodeQueryComponent(subjectCode))
      ..write('&mode=$mode');
    if (subjectName != null && subjectName.isNotEmpty) {
      buffer.write('&subjectName=${Uri.encodeQueryComponent(subjectName)}');
    }
    if (moduleCode != null && moduleCode.isNotEmpty) {
      buffer.write('&moduleCode=${Uri.encodeQueryComponent(moduleCode)}');
    }
    if (count != null && count > 0) {
      buffer.write('&count=$count');
    }
    return buffer.toString();
  }

  /// 构造模拟考试深链；[resume] 为 true 时恢复本地未交卷批次。
  static String softExamMockExam({
    required String subjectCode,
    String? subjectName,
    bool resume = false,
  }) {
    final StringBuffer buffer = StringBuffer('$softExam/mock-exam?subjectCode=')
      ..write(Uri.encodeQueryComponent(subjectCode));
    if (subjectName != null && subjectName.isNotEmpty) {
      buffer.write('&subjectName=${Uri.encodeQueryComponent(subjectName)}');
    }
    if (resume) buffer.write('&resume=1');
    return buffer.toString();
  }

  /// 构造论文练习深链。
  static String softExamEssayPractice({
    required String subjectCode,
    String? subjectName,
  }) {
    final StringBuffer buffer = StringBuffer('$softExam/essay?subjectCode=')
      ..write(Uri.encodeQueryComponent(subjectCode));
    if (subjectName != null && subjectName.isNotEmpty) {
      buffer.write('&subjectName=${Uri.encodeQueryComponent(subjectName)}');
    }
    return buffer.toString();
  }

  /// 构造论文编辑深链（草稿 / 未评分论文继续作答）。
  static String softExamEssayEditor(int id) => '$softExam/essay?id=$id';

  /// 构造论文详情深链（只读查看评阅结果）。
  static String softExamEssayDetail(int id) => '$softExam/essay-detail?id=$id';

  /// 构造模拟考试成绩深链。
  static String softExamExamResult(String batchNo) =>
      '$softExam/exam-result?batchNo=${Uri.encodeQueryComponent(batchNo)}';

  /// 构造错题本深链。
  static String softExamWrongBook({String? subjectCode, String? subjectName}) {
    if (subjectCode == null || subjectCode.isEmpty) {
      return '$softExam/wrong-book';
    }
    final StringBuffer buffer = StringBuffer('$softExam/wrong-book?subjectCode=')
      ..write(Uri.encodeQueryComponent(subjectCode));
    if (subjectName != null && subjectName.isNotEmpty) {
      buffer.write('&subjectName=${Uri.encodeQueryComponent(subjectName)}');
    }
    return buffer.toString();
  }

  /// 构造知识点章节列表深链。
  static String softExamKnowledgeChapters({
    required String subjectCode,
    String? subjectName,
  }) {
    final StringBuffer buffer =
        StringBuffer('$softExam/knowledge-chapters?subjectCode=')
          ..write(Uri.encodeQueryComponent(subjectCode));
    if (subjectName != null && subjectName.isNotEmpty) {
      buffer.write('&subjectName=${Uri.encodeQueryComponent(subjectName)}');
    }
    return buffer.toString();
  }

  /// 构造知识点随机阅读深链；[chapterName] 为空表示全科目随机。
  static String softExamKnowledge({
    required String subjectCode,
    String? subjectName,
    String? chapterName,
  }) {
    final StringBuffer buffer =
        StringBuffer('$softExam/knowledge?subjectCode=')
          ..write(Uri.encodeQueryComponent(subjectCode));
    if (subjectName != null && subjectName.isNotEmpty) {
      buffer.write('&subjectName=${Uri.encodeQueryComponent(subjectName)}');
    }
    if (chapterName != null && chapterName.isNotEmpty) {
      buffer.write('&chapterName=${Uri.encodeQueryComponent(chapterName)}');
    }
    return buffer.toString();
  }
}
