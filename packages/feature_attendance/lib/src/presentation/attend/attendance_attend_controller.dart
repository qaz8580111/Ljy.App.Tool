import 'package:business_api/business_api.dart';
import 'package:flutter/foundation.dart';

import '../../data/attendance_exceptions.dart';
import '../../data/models/attendance_models.dart';
import '../../domain/attendance_repository.dart';
import '../../utils/attendance_date_utils.dart';

/// 考勤记录 Tab 状态。
class AttendanceAttendController extends ChangeNotifier {
  AttendanceAttendController({required this.repository, required this.auth});

  /// 类型下拉文案，与接口 type 值一一对应。
  static const List<String> typeLabels = <String>['默认', '同步数据'];
  static const List<String> typeValues = <String>['', '同步数据'];

  final AttendanceRepository repository;
  final AuthService auth;

  DateTime date = DateTime.now();
  int typeIndex = 0;
  List<AttendRecord> records = const <AttendRecord>[];
  bool loading = false;
  bool searched = false;
  String? error;

  bool get isLoggedIn => auth.isLoggedIn;

  String get dateText => attendanceFormatDate(date);

  String get typeValue => typeValues[typeIndex];

  void setDate(DateTime value) {
    date = value;
    notifyListeners();
  }

  void setTypeIndex(int value) {
    if (typeIndex == value) return;
    typeIndex = value;
    notifyListeners();
  }

  /// 执行查询，返回需要 Toast 的文案；空串表示无需提示。
  Future<String> search() async {
    if (loading) return '';

    final String? token = auth.userId;
    if (token == null) {
      records = const <AttendRecord>[];
      searched = true;
      error = '用户未登录';
      notifyListeners();
      return '用户未登录';
    }

    loading = true;
    error = null;
    notifyListeners();

    try {
      records = await repository.fetchAttend(
        token: token,
        type: typeValue,
        date: dateText,
      );
      searched = true;
      return records.isEmpty ? '未查询到数据' : '查询成功';
    } on AttendanceException catch (exception) {
      records = const <AttendRecord>[];
      searched = true;
      error = exception.message;
      return exception.message;
    } catch (_) {
      records = const <AttendRecord>[];
      searched = true;
      error = '获取失败';
      return '获取失败';
    } finally {
      loading = false;
      notifyListeners();
    }
  }
}
