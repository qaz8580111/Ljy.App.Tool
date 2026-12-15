import 'package:app_core/app_core.dart';
import 'package:business_api/business_api.dart';
import 'package:material_ui/material_ui.dart';

import 'data/attendance_api.dart';
import 'data/attendance_api_impl.dart';
import 'domain/attendance_repository.dart';
import 'presentation/attendance_home_page.dart';

/// 考勤模块：入口即应用首页 `/attendance`，打卡 / 审批 / 统计为主页内的底部导航。
class AttendanceModule extends AppModule {
  const AttendanceModule();

  @override
  ModuleManifest get manifest => const ModuleManifest(
        id: 'attendance',
        title: '考勤',
        icon: Icons.event_available_outlined,
        routePrefix: AppRoutes.attendance,
        description: '考勤记录、工作流记录与加班统计',
        order: 20,
      );

  @override
  Widget buildEntry(BuildContext context) => const AttendanceHomePage();

  @override
  Future<void> registerServices(ServiceLocator locator) async {
    locator.registerSingleton<AttendanceApi>(AttendanceApiImpl());
    locator.registerLazySingleton<AttendanceRepository>(
      (ServiceLocator locator) =>
          AttendanceRepository(api: locator.locate<AttendanceApi>()),
    );
  }
}
