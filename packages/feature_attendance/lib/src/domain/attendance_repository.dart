import '../data/attendance_api.dart';
import '../data/models/attendance_models.dart';
import '../utils/attendance_date_utils.dart';

/// 考勤领域仓储：对表现层屏蔽接口细节，并承担轻量的数据整理。
class AttendanceRepository {
  AttendanceRepository({required this.api});

  final AttendanceApi api;

  Future<List<AttendRecord>> fetchAttend({
    required String token,
    required String type,
    required String date,
  }) =>
      api.fetchAttend(token: token, type: type, date: date);

  Future<List<WorkflowRecord>> fetchWorkflow({
    required String token,
    required String type,
    required String startDate,
    required String endDate,
    required String cate,
    required String userId,
  }) =>
      api.fetchWorkflow(
        token: token,
        type: type,
        startDate: startDate,
        endDate: endDate,
        cate: cate,
        userId: userId,
      );

  /// 删除单条审批记录，返回受影响行数（0 表示服务端已无该记录）。
  Future<int> deleteWorkflow({
    required String token,
    required int id,
  }) =>
      api.deleteWorkflow(token: token, ids: <int>[id]);

  /// 加班统计：月份按时间倒序排列，默认展示最近一个月。
  Future<AttendanceJbResult> fetchJbInfo({required String token}) async {
    final Map<String, List<JbRecord>> groups =
        await api.fetchJbInfo(token: token);
    final List<String> months = groups.keys.toList()
      ..sort(
        (String a, String b) => attendanceParseMonthLabel(b)
            .compareTo(attendanceParseMonthLabel(a)),
      );
    return AttendanceJbResult(groups: groups, months: months);
  }

  Future<List<WorkUser>> fetchUsers({required String token}) =>
      api.fetchUsers(token: token);
}

/// 加班统计结果：分组数据 + 已排序的月份列表。
class AttendanceJbResult {
  const AttendanceJbResult({required this.groups, required this.months});

  final Map<String, List<JbRecord>> groups;
  final List<String> months;
}
