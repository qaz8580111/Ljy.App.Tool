import 'package:business_api/business_api.dart';

import 'ledger_api.dart';
import 'ledger_api_client.dart';
import 'ledger_exceptions.dart';
import 'ledger_json.dart';
import 'models/ledger_models.dart';

/// 记账接口实现：全部请求集中在这里，保证路径、参数、超时风格统一。
class LedgerApiImpl implements LedgerApi {
  LedgerApiImpl({LedgerApiClient? client})
    : client = client ?? LedgerApiClient();

  static const String _prefixKey = 'LEDGER_API_PREFIX';
  static final String _prefix = requireApiRoutePrefix(
    _prefixKey,
    const String.fromEnvironment(_prefixKey),
    LedgerNetworkException.new,
  );

  final LedgerApiClient client;

  @override
  String resolveIcon(String raw) => client.resolveUrl(raw);

  @override
  Future<List<LedgerBook>> fetchBooks({String? token}) async {
    final Object? data = await client.get(
      '$_prefix/GetLedgerList',
      token: token,
    );
    final List<LedgerBook> books = <LedgerBook>[];
    for (final Map<String, dynamic> item in ledgerAsMapList(data)) {
      final LedgerBook book = LedgerBook.fromJson(item);
      if (book.name.isNotEmpty) books.add(book);
    }
    return books;
  }

  @override
  Future<LedgerMonthSummary> fetchMonthSummary(
    String ledger,
    String yearMonth, {
    String? token,
  }) async {
    final Object? data = await client.post(
      '$_prefix/GetMonthStatistics',
      body: <String, Object>{'Ledger': ledger, 'YearMonth': yearMonth},
      token: token,
    );
    final Map<String, dynamic>? map = ledgerAsMap(data);
    return map == null
        ? LedgerMonthSummary.empty
        : LedgerMonthSummary.fromJson(map);
  }

  @override
  Future<List<LedgerDayGroup>> fetchRecords(
    String ledger,
    int page, {
    String? token,
  }) async {
    final Object? data = await client.post(
      '$_prefix/GetRecordList',
      body: <String, Object>{'Ledger': ledger, 'Page': page},
      token: token,
    );
    final Map<String, dynamic>? map = ledgerAsMap(data);
    if (map == null) return const <LedgerDayGroup>[];
    final List<LedgerDayGroup> groups = <LedgerDayGroup>[];
    for (final Map<String, dynamic> item in ledgerAsMapList(map['DateList'])) {
      final LedgerDayGroup group = LedgerDayGroup.fromJson(item);
      // 空分组不参与渲染，直接丢弃，避免列表出现空白日期。
      if (group.details.isNotEmpty) groups.add(group);
    }
    return groups;
  }

  @override
  Future<List<LedgerCategoryItem>> fetchCategories(
    int cateId,
    String type, {
    String? token,
  }) async {
    final Object? data = await client.post(
      '$_prefix/GetCategoryList',
      body: <String, Object>{'CateId': cateId, 'Type': type},
      token: token,
    );
    return <LedgerCategoryItem>[
      for (final Map<String, dynamic> item in ledgerAsMapList(data))
        LedgerCategoryItem.fromJson(item),
    ];
  }

  @override
  Future<LedgerRecordDetail> fetchRecordDetail(int id, {String? token}) async {
    final Object? data = await client.get(
      '$_prefix/GetRecordDetail',
      query: <String, String>{'id': '$id'},
      token: token,
    );
    final Map<String, dynamic>? map = ledgerAsMap(data);
    if (map == null) throw const LedgerParseException();
    return LedgerRecordDetail.fromJson(map);
  }

  @override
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
  }) async {
    final Object? data = await client.post(
      '$_prefix/SaveRecord',
      body: <String, Object>{
        // 新增传 0、编辑传原 Id，与原小程序一致。
        'Id': id ?? 0,
        'Ledger': ledger,
        'RecordDate': recordDate,
        'Cate1': cate1,
        'Cate2': cate2,
        'Type': type,
        'Amount': amount,
        'Remark': remark,
        'OperateUser': operateUser,
      },
      token: token,
    );
    return ledgerAsInt(data);
  }

  @override
  Future<void> deleteRecord(int id, {String? token}) async {
    // 删除走 GET + 查询参数（不是路径参数），避免 404。
    await client.get(
      '$_prefix/DeleteRecord',
      query: <String, String>{'id': '$id'},
      token: token,
    );
  }

  @override
  Future<LedgerChartStatistics> fetchChartStatistics({
    required String ledger,
    required String sdate,
    required String edate,
    required String type,
    String? token,
  }) async {
    final Object? data = await client.post(
      '$_prefix/GetChartStatistics',
      body: <String, Object>{
        'Ledger': ledger,
        'Sdate': sdate,
        'Edate': edate,
        'Type': type,
      },
      token: token,
    );
    final Map<String, dynamic>? map = ledgerAsMap(data);
    return map == null
        ? LedgerChartStatistics.empty
        : LedgerChartStatistics.fromJson(map);
  }

  @override
  Future<List<LedgerChartBar>> fetchChartBars({
    required String ledger,
    required String queryType,
    required String type,
    String? token,
  }) async {
    final Object? data = await client.post(
      '$_prefix/GetChartArray',
      body: <String, Object>{
        'Ledger': ledger,
        'QueryType': queryType,
        'Type': type,
      },
      token: token,
    );
    return <LedgerChartBar>[
      for (final Map<String, dynamic> item in ledgerAsMapList(data))
        LedgerChartBar.fromJson(item),
    ];
  }
}
