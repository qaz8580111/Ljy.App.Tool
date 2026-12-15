import 'models/ledger_models.dart';

/// 记账接口契约：页面只依赖本接口，实现由 [LedgerApiImpl] 提供。
///
/// 路径约定（均已与线上接口核对，避免 404）：
/// - `GET  GetLedgerList`
/// - `POST GetMonthStatistics`
/// - `POST GetRecordList`
/// - `POST GetCategoryList`
/// - `GET  GetRecordDetail?id=`
/// - `POST SaveRecord`
/// - `GET  DeleteRecord?id=`
/// - `POST GetChartStatistics`
/// - `POST GetChartArray`
abstract interface class LedgerApi {
  /// 分类图标可能是相对路径，统一在这里拼接 BaseURL。
  String resolveIcon(String raw);

  /// 账本列表；空列表代表服务端未建账本。
  Future<List<LedgerBook>> fetchBooks({String? token});

  /// 月度收支总计，[yearMonth] 固定 `yyyy-MM`（带前导零）。
  Future<LedgerMonthSummary> fetchMonthSummary(
    String ledger,
    String yearMonth, {
    String? token,
  });

  /// 账单列表（按日分组），[page] 从 1 开始。
  Future<List<LedgerDayGroup>> fetchRecords(
    String ledger,
    int page, {
    String? token,
  });

  /// 分类列表，[cateId] 为 0 取一级分类，否则取该一级分类下的二级分类。
  Future<List<LedgerCategoryItem>> fetchCategories(
    int cateId,
    String type, {
    String? token,
  });

  /// 账单详情。
  Future<LedgerRecordDetail> fetchRecordDetail(int id, {String? token});

  /// 新增或编辑账单，返回记录主键（新增时由服务端生成）。
  Future<int> saveRecord({
    int? id,
    required String ledger,
    required String recordDate,
    required String cate1,
    required String cate2,
    required String type,
    required double amount,
    required String remark,
    required String operateUser,
    String? token,
  });

  /// 删除账单。
  Future<void> deleteRecord(int id, {String? token});

  /// 图表统计（总额 + 分类占比）。
  Future<LedgerChartStatistics> fetchChartStatistics({
    required String ledger,
    required String sdate,
    required String edate,
    required String type,
    String? token,
  });

  /// 柱状图数据，[queryType] 取值 `week / month / year / total`。
  Future<List<LedgerChartBar>> fetchChartBars({
    required String ledger,
    required String queryType,
    required String type,
    String? token,
  });
}
