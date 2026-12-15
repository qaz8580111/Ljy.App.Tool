import '../data/ledger_api.dart';
import '../data/models/ledger_models.dart';

/// 记账领域层：页面只依赖这里，不直接接触 HTTP 细节。
class LedgerRepository {
  LedgerRepository({required this.api});

  final LedgerApi api;

  String iconUrl(String raw) => api.resolveIcon(raw);

  Future<List<LedgerBook>> fetchBooks({String? token}) =>
      api.fetchBooks(token: token);

  Future<LedgerMonthSummary> fetchMonthSummary(
    String ledger,
    String yearMonth, {
    String? token,
  }) => api.fetchMonthSummary(ledger, yearMonth, token: token);

  Future<List<LedgerDayGroup>> fetchRecords(
    String ledger,
    int page, {
    String? token,
  }) => api.fetchRecords(ledger, page, token: token);

  Future<List<LedgerCategoryItem>> fetchCategories(
    int cateId,
    String type, {
    String? token,
  }) => api.fetchCategories(cateId, type, token: token);

  Future<LedgerRecordDetail> fetchRecordDetail(int id, {String? token}) =>
      api.fetchRecordDetail(id, token: token);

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
  }) => api.saveRecord(
    id: id,
    ledger: ledger,
    recordDate: recordDate,
    cate1: cate1,
    cate2: cate2,
    type: type,
    amount: amount,
    remark: remark,
    operateUser: operateUser,
    token: token,
  );

  Future<void> deleteRecord(int id, {String? token}) =>
      api.deleteRecord(id, token: token);

  Future<LedgerChartStatistics> fetchChartStatistics({
    required String ledger,
    required String sdate,
    required String edate,
    required String type,
    String? token,
  }) => api.fetchChartStatistics(
    ledger: ledger,
    sdate: sdate,
    edate: edate,
    type: type,
    token: token,
  );

  Future<List<LedgerChartBar>> fetchChartBars({
    required String ledger,
    required String queryType,
    required String type,
    String? token,
  }) => api.fetchChartBars(
    ledger: ledger,
    queryType: queryType,
    type: type,
    token: token,
  );
}
