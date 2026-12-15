import 'package:business_api/business_api.dart';
import 'package:flutter/foundation.dart';

import '../../data/attendance_exceptions.dart';
import '../../data/models/attendance_models.dart';
import '../../domain/attendance_repository.dart';
import '../../utils/attendance_date_utils.dart';

/// 加班统计 Tab 状态：按月分组，本地切换月份无需再次请求。
class AttendanceJbController extends ChangeNotifier {
  AttendanceJbController({required this.repository, required this.auth});

  final AttendanceRepository repository;
  final AuthService auth;

  Map<String, List<JbRecord>> groups = const <String, List<JbRecord>>{};
  List<String> months = const <String>[];
  String selectedMonth = '';
  bool loading = false;
  bool searched = false;
  String? error;

  bool get isLoggedIn => auth.isLoggedIn;

  List<JbRecord> get records => groups[selectedMonth] ?? const <JbRecord>[];

  void selectMonth(String month) {
    if (selectedMonth == month) return;
    selectedMonth = month;
    notifyListeners();
  }

  /// 执行查询，返回需要 Toast 的文案；空串表示无需提示。
  Future<String> search() async {
    if (loading) return '';

    final String? token = auth.userId;
    if (token == null) {
      groups = const <String, List<JbRecord>>{};
      months = const <String>[];
      searched = true;
      error = '用户未登录';
      notifyListeners();
      return '用户未登录';
    }

    loading = true;
    error = null;
    notifyListeners();

    try {
      final AttendanceJbResult result =
          await repository.fetchJbInfo(token: token);
      groups = result.groups;
      months = result.months;
      selectedMonth = _defaultMonth(result.months);
      searched = true;
      return result.months.isEmpty ? '未查询到数据' : '查询成功';
    } on AttendanceException catch (exception) {
      groups = const <String, List<JbRecord>>{};
      months = const <String>[];
      searched = true;
      error = exception.message;
      return exception.message;
    } catch (_) {
      groups = const <String, List<JbRecord>>{};
      months = const <String>[];
      searched = true;
      error = '获取失败';
      return '获取失败';
    } finally {
      loading = false;
      notifyListeners();
    }
  }

  /// 优先当前月，其次最近一个月。
  static String _defaultMonth(List<String> months) {
    if (months.isEmpty) return '';
    final String current = attendanceMonthLabel(DateTime.now());
    return months.contains(current) ? current : months.first;
  }
}
