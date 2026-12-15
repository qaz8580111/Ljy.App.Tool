import 'package:business_api/business_api.dart';

import 'attendance_api.dart';
import 'attendance_api_client.dart';
import 'attendance_exceptions.dart';
import 'attendance_json.dart';
import 'models/attendance_models.dart';

/// 考勤后端接口实现。
class AttendanceApiImpl implements AttendanceApi {
  AttendanceApiImpl({AttendanceApiClient? client})
      : _client = client ?? AttendanceApiClient();

  static const String _prefixKey = 'ATTENDANCE_API_PREFIX';
  static final String _prefix = requireApiRoutePrefix(
    _prefixKey,
    const String.fromEnvironment(_prefixKey),
    AttendanceNetworkException.new,
  );

  final AttendanceApiClient _client;

  /// 「同步数据」会触发服务端实时抓取，耗时明显长于普通查询。
  static const Duration _syncTimeout = Duration(seconds: 180);

  @override
  Future<List<AttendRecord>> fetchAttend({
    required String token,
    required String type,
    required String date,
  }) async {
    final Object? data = await _client.postData(
      '$_prefix/record/attend',
      token: token,
      body: <String, dynamic>{'type': type, 'date': date},
      timeout: type.isEmpty ? null : _syncTimeout,
    );
    return attendanceAsMapList(data)
        .map(AttendRecord.fromJson)
        .toList(growable: false);
  }

  @override
  Future<List<WorkflowRecord>> fetchWorkflow({
    required String token,
    required String type,
    required String startDate,
    required String endDate,
    required String cate,
    required String userId,
  }) async {
    final Object? data = await _client.postData(
      '$_prefix/record/workflow',
      token: token,
      body: <String, dynamic>{
        'type': type,
        'startdate': startDate,
        'enddate': endDate,
        'cate': cate,
        'userId': userId,
      },
      timeout: type.isEmpty ? null : _syncTimeout,
    );

    // 服务端返回 `[{Id, MainContent}]`，无正文的脏数据直接剔除。
    return attendanceAsMapList(data)
        .map(WorkflowRecord.fromJson)
        .where((WorkflowRecord record) => record.content.isNotEmpty)
        .toList(growable: false);
  }

  @override
  Future<int> deleteWorkflow({
    required String token,
    required List<int> ids,
  }) async {
    // 与服务端一致：过滤非正主键并去重，避免无意义请求。
    final List<int> valid =
        ids.where((int id) => id > 0).toSet().toList(growable: false);
    if (valid.isEmpty) return 0;

    final Object? data = await _client.postData(
      '$_prefix/record/workflow/delete',
      token: token,
      body: valid,
    );
    return attendanceAsInt(data);
  }

  @override
  Future<Map<String, List<JbRecord>>> fetchJbInfo({required String token}) async {
    final Object? data = await _client.getData(
      '$_prefix/data/jbinfo',
      token: token,
    );
    final Map<String, dynamic>? map = attendanceAsMap(data);
    if (map == null) {
      throw const AttendanceParseException('加班统计数据格式异常');
    }

    return <String, List<JbRecord>>{
      for (final MapEntry<String, dynamic> entry in map.entries)
        entry.key: attendanceAsMapList(entry.value)
            .map(JbRecord.fromJson)
            .toList(growable: false),
    };
  }

  @override
  Future<List<WorkUser>> fetchUsers({required String token}) async {
    final Object? data = await _client.getData(
      '$_prefix/user/list',
      token: token,
    );
    return attendanceAsMapList(data)
        .map(WorkUser.fromJson)
        .where((WorkUser user) => user.appUserId.isNotEmpty)
        .toList(growable: false);
  }
}
