import 'models/attendance_models.dart';

/// 考勤接口契约。
///
/// 所有接口都以 [token] 作为 `UserToken` 请求头，服务端返回
/// `{Code, Message, Data}` 包裹结构。
abstract interface class AttendanceApi {
  /// 考勤记录：`POST record/attend`，body `{type, date}`。
  Future<List<AttendRecord>> fetchAttend({
    required String token,
    required String type,
    required String date,
  });

  /// 工作流记录：`POST record/workflow`，
  /// body `{type, startdate, enddate, cate, userId}`，返回 `[{Id, MainContent}]`。
  Future<List<WorkflowRecord>> fetchWorkflow({
    required String token,
    required String type,
    required String startDate,
    required String endDate,
    required String cate,
    required String userId,
  });

  /// 删除审批记录（软删除）：`POST record/workflow/delete`，
  /// body 为主键数组，返回受影响行数。
  Future<int> deleteWorkflow({
    required String token,
    required List<int> ids,
  });

  /// 加班统计：`GET data/jbinfo`，返回「月份 → 人员列表」。
  Future<Map<String, List<JbRecord>>> fetchJbInfo({required String token});

  /// 审批用户列表：`GET user/list`。
  Future<List<WorkUser>> fetchUsers({required String token});
}
