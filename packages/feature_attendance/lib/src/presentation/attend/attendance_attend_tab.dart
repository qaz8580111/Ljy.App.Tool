import 'package:app_core/app_core.dart';
import 'package:app_ui/app_ui.dart';
import 'package:business_api/business_api.dart';
import 'package:material_ui/material_ui.dart';

import '../../data/models/attendance_models.dart';
import '../../domain/attendance_repository.dart';
import '../widgets/attendance_field_box.dart';
import '../widgets/attendance_table_card.dart';
import 'attendance_attend_controller.dart';

/// 考勤记录：日期 + 类型 → 姓名 / 上下班时间 / 备注。
class AttendanceAttendTab extends StatefulWidget {
  const AttendanceAttendTab({super.key});

  @override
  State<AttendanceAttendTab> createState() => _AttendanceAttendTabState();
}

class _AttendanceAttendTabState extends State<AttendanceAttendTab> {
  static const TextStyle _itemStyle =
      TextStyle(fontSize: 14, color: Color(0xFF1F2329));

  late final AttendanceAttendController _controller;

  @override
  void initState() {
    super.initState();
    final ServiceLocator locator = ServiceLocator.instance;
    _controller = AttendanceAttendController(
      repository: locator.locate<AttendanceRepository>(),
      auth: locator.locate<AuthService>(),
    );
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  Future<void> _search() async {
    final String message = await _controller.search();
    if (!mounted || message.isEmpty) return;
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(
        SnackBar(
          content: Text(message),
          behavior: SnackBarBehavior.floating,
          duration: const Duration(milliseconds: 1600),
        ),
      );
  }

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: _controller,
      builder: (BuildContext context, Widget? child) {
        return Column(
          children: <Widget>[
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 16, 16, 12),
              child: Row(
                children: <Widget>[
                  Expanded(
                    child: AttendanceDateField(
                      label: '日期',
                      value: _controller.date,
                      onChanged: _controller.setDate,
                    ),
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: AttendanceDropdownField<int>(
                      label: '类型',
                      value: _controller.typeIndex,
                      items: <DropdownMenuItem<int>>[
                        for (int i = 0;
                            i < AttendanceAttendController.typeLabels.length;
                            i++)
                          DropdownMenuItem<int>(
                            value: i,
                            child: Text(
                              AttendanceAttendController.typeLabels[i],
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: _itemStyle,
                            ),
                          ),
                      ],
                      onChanged: (int? value) {
                        if (value != null) _controller.setTypeIndex(value);
                      },
                    ),
                  ),
                  const SizedBox(width: 8),
                  SizedBox(
                    width: 88,
                    height: 44,
                    child: FilledButton(
                      onPressed: _controller.loading ? null : _search,
                      style: FilledButton.styleFrom(
                        minimumSize: const Size(0, 44),
                        padding: EdgeInsets.zero,
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(8),
                        ),
                      ),
                      child: const Text(
                        '查询',
                        style: TextStyle(fontSize: 14, fontWeight: FontWeight.w600),
                      ),
                    ),
                  ),
                ],
              ),
            ),
            Expanded(child: _buildBody()),
          ],
        );
      },
    );
  }

  Widget _buildBody() {
    if (_controller.loading && _controller.records.isEmpty) {
      return const StateView.loading(message: '加载中…');
    }
    if (_controller.records.isEmpty) {
      final String? error = _controller.error;
      if (error != null) {
        return StateView(
          type: AppStateType.error,
          title: '获取失败',
          message: error,
          actionLabel: '重试',
          onAction: _search,
        );
      }
      return const StateView(message: '暂无数据');
    }

    return Stack(
      children: <Widget>[
        ListView(
          padding: const EdgeInsets.fromLTRB(16, 0, 16, 24),
          children: <Widget>[
            AttendanceTableCard(
              headers: const <String>['姓名', '上班时间', '下班时间', '备注'],
              rows: <List<Widget>>[
                for (final AttendRecord record in _controller.records)
                  <Widget>[
                    attendanceTableCell(record.userName),
                    attendanceTableCell(record.onDutyText),
                    attendanceTableCell(record.offDutyText),
                    _remarkCell(record.remark),
                  ],
              ],
            ),
          ],
        ),
        if (_controller.loading)
          const Positioned.fill(
            child: ColoredBox(
              color: Color(0x33FFFFFF),
              child: Center(
                child: SizedBox(
                  width: 22,
                  height: 22,
                  child: CircularProgressIndicator(strokeWidth: 2),
                ),
              ),
            ),
          ),
      ],
    );
  }

  Widget _remarkCell(String? remark) {
    if (remark == null || remark.isEmpty) return attendanceTableCell('-');
    return Center(
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
        decoration: BoxDecoration(
          color: const Color(0xFFFEF3C7),
          borderRadius: BorderRadius.circular(6),
        ),
        child: Text(
          remark,
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: const TextStyle(fontSize: 11, color: Color(0xFFB45309)),
        ),
      ),
    );
  }
}
