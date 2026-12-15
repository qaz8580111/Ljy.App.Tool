import 'package:app_core/app_core.dart';
import 'package:app_ui/app_ui.dart';
import 'package:business_api/business_api.dart';
import 'package:material_ui/material_ui.dart';

import 'attend/attendance_attend_tab.dart';
import 'jb/attendance_jb_tab.dart';
import 'workflow/attendance_workflow_tab.dart';

/// 考勤应用首页：打卡 / 审批 / 统计 三个一级页面。
///
/// 未登录时整页只给登录引导，不渲染底部导航——三个 tab 都依赖账号鉴权，
/// 空壳 tab 没有意义；登录成功后由 [AuthService.changes] 自动切到 tab 结构。
class AttendanceHomePage extends StatelessWidget {
  const AttendanceHomePage({super.key});

  @override
  Widget build(BuildContext context) {
    final AuthService auth = ServiceLocator.instance.locate<AuthService>();

    return StreamBuilder<String?>(
      stream: auth.changes,
      initialData: auth.userId,
      builder: (BuildContext context, AsyncSnapshot<String?> snapshot) {
        if (snapshot.data == null) {
          return AppPage(
            title: '考勤',
            child: StateView(
              title: '登录后查询考勤',
              message: '考勤数据需要账号鉴权。',
              actionLabel: '去登录',
              onAction: () => ServiceLocator.instance
                  .locate<RouteService>()
                  .push(AppRoutes.login),
            ),
          );
        }

        // 每个 tab 内部仍是标准 AppPage：返回箭头、标题居中与安全区规范一致。
        return AppTabScaffold(
          items: <AppTabItem>[
            AppTabItem(
              label: '打卡',
              icon: Icons.schedule_outlined,
              activeIcon: Icons.schedule,
            ),
            AppTabItem(
              label: '审批',
              icon: Icons.fact_check_outlined,
              activeIcon: Icons.fact_check,
            ),
            AppTabItem(
              label: '统计',
              icon: Icons.insights_outlined,
              activeIcon: Icons.insights,
            ),
          ],
          children: <Widget>[
            AppPage(title: '打卡', child: AttendanceAttendTab()),
            AppPage(title: '审批', child: AttendanceWorkflowTab()),
            AppPage(title: '统计', child: AttendanceJbTab()),
          ],
        );
      },
    );
  }
}