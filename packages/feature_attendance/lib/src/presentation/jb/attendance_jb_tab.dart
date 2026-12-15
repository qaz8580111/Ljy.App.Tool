import 'package:app_core/app_core.dart';
import 'package:app_ui/app_ui.dart';
import 'package:business_api/business_api.dart';
import 'package:material_ui/material_ui.dart';

import '../../data/models/attendance_models.dart';
import '../../domain/attendance_repository.dart';
import '../widgets/attendance_table_card.dart';
import 'attendance_jb_controller.dart';

/// 加班统计：查询后按月分组，本地切换月份。
class AttendanceJbTab extends StatefulWidget {
  const AttendanceJbTab({super.key});

  @override
  State<AttendanceJbTab> createState() => _AttendanceJbTabState();
}

class _AttendanceJbTabState extends State<AttendanceJbTab> {
  late final AttendanceJbController _controller;

  @override
  void initState() {
    super.initState();
    final ServiceLocator locator = ServiceLocator.instance;
    _controller = AttendanceJbController(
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
              padding: const EdgeInsets.fromLTRB(16, 16, 16, 0),
              child: SizedBox(
                width: double.infinity,
                height: 48,
                child: FilledButton(
                  onPressed: _controller.loading ? null : _search,
                  style: FilledButton.styleFrom(
                    minimumSize: const Size(0, 48),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(8),
                    ),
                  ),
                  child: const Text(
                    '查询加班统计',
                    style: TextStyle(fontSize: 15, fontWeight: FontWeight.w600),
                  ),
                ),
              ),
            ),
            if (_controller.months.isNotEmpty)
              Padding(
                padding: const EdgeInsets.fromLTRB(16, 14, 16, 0),
                child: Align(
                  alignment: Alignment.centerLeft,
                  child: Wrap(
                    spacing: 8,
                    runSpacing: 8,
                    children: <Widget>[
                      for (final String month in _controller.months)
                        _buildMonthChip(month),
                    ],
                  ),
                ),
              ),
            const SizedBox(height: 12),
            Expanded(child: _buildBody()),
          ],
        );
      },
    );
  }

  Widget _buildMonthChip(String month) {
    final bool selected = month == _controller.selectedMonth;
    return GestureDetector(
      onTap: () => _controller.selectMonth(month),
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 150),
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 7),
        decoration: BoxDecoration(
          color: selected ? const Color(0xFF2F6BFF) : Colors.white,
          borderRadius: BorderRadius.circular(16),
          border: Border.all(
            color: selected ? const Color(0xFF2F6BFF) : const Color(0xFFE5E7EB),
          ),
        ),
        child: Text(
          month,
          style: TextStyle(
            fontSize: 13,
            fontWeight: selected ? FontWeight.w600 : FontWeight.w400,
            color: selected ? Colors.white : const Color(0xFF5B6270),
          ),
        ),
      ),
    );
  }

  Widget _buildBody() {
    if (_controller.loading && _controller.months.isEmpty) {
      return const StateView.loading(message: '加载中…');
    }
    if (_controller.months.isEmpty) {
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
            Padding(
              padding: const EdgeInsets.only(bottom: 10, left: 2),
              child: Text(
                _controller.selectedMonth,
                style: const TextStyle(
                  fontSize: 13,
                  fontWeight: FontWeight.w600,
                  color: Color(0xFF444B57),
                ),
              ),
            ),
            AttendanceTableCard(
              headers: const <String>['姓名', '加班时长(小时)'],
              rows: <List<Widget>>[
                for (final JbRecord record in _controller.records)
                  <Widget>[
                    attendanceTableCell(record.userName),
                    attendanceTableCell(record.totalText),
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
}
