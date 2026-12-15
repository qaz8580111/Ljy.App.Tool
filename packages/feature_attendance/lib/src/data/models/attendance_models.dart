import '../attendance_json.dart';

/// 考勤记录：`POST record/attend` 返回项。
class AttendRecord {
  const AttendRecord({
    required this.userName,
    this.onDutyTime,
    this.offDutyTime,
    this.remark,
  });

  final String userName;
  final String? onDutyTime;
  final String? offDutyTime;
  final String? remark;

  /// 服务端未打卡时可能返回空串，统一显示为 `-`。
  String get onDutyText => onDutyTime ?? '-';

  String get offDutyText => offDutyTime ?? '-';

  String get remarkText => remark ?? '-';

  factory AttendRecord.fromJson(Map<String, dynamic> json) {
    final String userName = attendanceAsString(
      json['UserName'] ?? json['userName'] ?? json['Name'],
      fallback: '未知人员',
    );
    return AttendRecord(
      userName: userName,
      onDutyTime: attendanceAsNullableString(
        json['OnDutyTime'] ?? json['onDutyTime'] ?? json['OnDuty'],
      ),
      offDutyTime: attendanceAsNullableString(
        json['OffDutyTime'] ?? json['offDutyTime'] ?? json['OffDuty'],
      ),
      remark: attendanceAsNullableString(json['Remark'] ?? json['remark']),
    );
  }
}

/// 审批记录：`POST record/workflow` 返回项。
///
/// `Id` 用于删除，`MainContent` 是服务端拼好的多行展示文本。
class WorkflowRecord {
  const WorkflowRecord({required this.id, required this.content});

  /// `dd_workflowrecord.Id`；服务端可能返回 0 或负数，这种记录不可删除。
  final int id;
  final String content;

  bool get deletable => id > 0;

  factory WorkflowRecord.fromJson(Map<String, dynamic> json) {
    return WorkflowRecord(
      id: attendanceAsInt(json['Id'] ?? json['id']),
      content: attendanceAsString(
        json['MainContent'] ?? json['mainContent'],
      ),
    );
  }
}

/// 审批用户：`GET user/list` 返回项。
class WorkUser {
  const WorkUser({required this.appUserId, required this.name});

  final String appUserId;
  final String name;

  factory WorkUser.fromJson(Map<String, dynamic> json) {
    return WorkUser(
      appUserId: attendanceAsString(
        json['AppUserId'] ?? json['appUserId'] ?? json['UserId'] ?? json['Id'],
      ),
      name: attendanceAsString(
        json['Name'] ?? json['name'] ?? json['UserName'] ?? json['RealName'],
        fallback: '未命名',
      ),
    );
  }
}

/// 加班统计项：`GET data/jbinfo` 返回的按月分组项。
class JbRecord {
  const JbRecord({required this.userName, required this.total});

  final String userName;

  /// 累计加班时长（小时），保留服务端给出的精度。
  final double total;

  /// 与文档模型一致：整数补一位小数（9 → 9.0），其余保留原始精度。
  String get totalText {
    if (total == total.roundToDouble()) return total.toStringAsFixed(1);
    return total.toString();
  }

  factory JbRecord.fromJson(Map<String, dynamic> json) {
    return JbRecord(
      userName: attendanceAsString(
        json['UserName'] ?? json['userName'] ?? json['Name'],
        fallback: '未知人员',
      ),
      total: attendanceAsDouble(json['JbTotal'] ?? json['jbTotal'] ?? json['Total']),
    );
  }
}

double attendanceAsDouble(Object? value, {double fallback = 0}) {
  if (value is num) return value.toDouble();
  if (value is String) return double.tryParse(value.trim()) ?? fallback;
  return fallback;
}
