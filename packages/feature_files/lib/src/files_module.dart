import 'package:app_core/app_core.dart';
import 'package:business_api/business_api.dart';
import 'package:material_ui/material_ui.dart';

import 'data/files_api.dart';
import 'presentation/file_detail_page.dart';
import 'presentation/files_list_page.dart';

class FilesModule extends AppModule {
  const FilesModule();

  @override
  ModuleManifest get manifest => const ModuleManifest(
    id: 'files',
    title: '文件',
    icon: Icons.folder_outlined,
    routePrefix: AppRoutes.files,
    description: '查看、上传和管理文件',
    order: 35,
  );

  @override
  Widget buildEntry(BuildContext context) =>
      FilesListPage(api: ServiceLocator.instance.locate<FilesApi>());

  @override
  List<ModuleRoute> get routes => <ModuleRoute>[
    ModuleRoute(
      path: AppRoutes.fileDetailRelative,
      name: 'detail',
      builder: (context, route) => FileDetailPage(
        api: ServiceLocator.instance.locate<FilesApi>(),
        id: route.requireParam('id'),
      ),
    ),
  ];

  @override
  Future<void> registerServices(ServiceLocator locator) async {
    locator.registerLazySingleton<FilesApi>(
      (services) =>
          FilesApi(token: () => services.locate<AuthService>().userId),
    );
  }
}
