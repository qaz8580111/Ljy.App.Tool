import 'package:app_core/app_core.dart';
import 'package:app_ui/app_ui.dart';
import 'package:business_api/business_api.dart';
import 'package:material_ui/material_ui.dart';

import 'data/models/soft_exam_enums.dart';
import 'data/soft_exam_api.dart';
import 'data/soft_exam_api_impl.dart';
import 'data/soft_exam_session_store.dart';
import 'domain/soft_exam_repository.dart';
import 'presentation/essay_detail_page.dart';
import 'presentation/essay_editor_page.dart';
import 'presentation/essay_list_page.dart';
import 'presentation/exam_result_page.dart';
import 'presentation/knowledge_chapter_page.dart';
import 'presentation/knowledge_point_page.dart';
import 'presentation/mock_exam_page.dart';
import 'presentation/practice_page.dart';
import 'presentation/soft_exam_home_page.dart';
import 'presentation/wrong_book_page.dart';

/// 软考模块：科目选择 → 练习模式 → 各类作答流程。
///
/// 模块只依赖基础层与契约层，页面之间全部通过 URL 跳转，
/// 不直接持有其他业务模块的实例。
class SoftExamModule extends AppModule {
  const SoftExamModule();

  @override
  ModuleManifest get manifest => const ModuleManifest(
    id: 'soft_exam',
    title: '软考',
    icon: Icons.school_outlined,
    routePrefix: AppRoutes.softExam,
    description: '综合知识、案例分析与论文练习',
    order: 70,
  );

  @override
  Widget buildEntry(BuildContext context) => const SoftExamHomePage();

  @override
  List<ModuleRoute> get routes => <ModuleRoute>[
    ModuleRoute(
      path: AppRoutes.softExamPracticeRelative,
      name: 'practice',
      builder: (BuildContext context, ModuleRouteContext routeContext) {
        final Map<String, String> query = routeContext.uri.queryParameters;
        final String subjectCode = query['subjectCode']?.trim() ?? '';
        final int mode = int.tryParse(query['mode'] ?? '') ?? 0;
        if (subjectCode.isEmpty || !SePracticeMode.isValid(mode)) {
          return const _SeInvalidPage(title: '练习', message: '练习参数不完整，请返回重新选择');
        }
        return PracticePage(
          subjectCode: subjectCode,
          subjectName: query['subjectName'] ?? '',
          practiceMode: mode,
          moduleCode: query['moduleCode'],
          questionCount: int.tryParse(query['count'] ?? ''),
        );
      },
    ),
    ModuleRoute(
      path: AppRoutes.softExamMockExamRelative,
      name: 'mockExam',
      builder: (BuildContext context, ModuleRouteContext routeContext) {
        final Map<String, String> query = routeContext.uri.queryParameters;
        final String subjectCode = query['subjectCode']?.trim() ?? '';
        if (subjectCode.isEmpty) {
          return const _SeInvalidPage(title: '模拟考试', message: '缺少科目参数，请返回重新选择');
        }
        return MockExamPage(
          subjectCode: subjectCode,
          subjectName: query['subjectName'] ?? '',
          resume: query['resume'] == '1',
        );
      },
    ),
    ModuleRoute(
      path: AppRoutes.softExamEssayRelative,
      name: 'essay',
      builder: (BuildContext context, ModuleRouteContext routeContext) {
        final Map<String, String> query = routeContext.uri.queryParameters;
        final int? essayId = int.tryParse(query['id'] ?? '');
        if (essayId == null) {
          final String subjectCode = query['subjectCode']?.trim() ?? '';
          if (subjectCode.isEmpty) {
            return const _SeInvalidPage(title: '论文', message: '缺少论文参数，请返回重新选择');
          }
          return EssayEditorPage(
            subjectCode: subjectCode,
            subjectName: query['subjectName'] ?? '',
          );
        }
        return EssayEditorPage(essayId: essayId);
      },
    ),
    ModuleRoute(
      path: AppRoutes.softExamEssayDetailRelative,
      name: 'essayDetail',
      builder: (BuildContext context, ModuleRouteContext routeContext) {
        final int? essayId = int.tryParse(
          routeContext.uri.queryParameters['id'] ?? '',
        );
        if (essayId == null) {
          return const _SeInvalidPage(title: '论文详情', message: '缺少论文编号');
        }
        return EssayDetailPage(essayId: essayId);
      },
    ),
    ModuleRoute(
      path: AppRoutes.softExamExamResultRelative,
      name: 'examResult',
      builder: (BuildContext context, ModuleRouteContext routeContext) {
        final String batchNo =
            routeContext.uri.queryParameters['batchNo']?.trim() ?? '';
        if (batchNo.isEmpty) {
          return const _SeInvalidPage(title: '考试成绩', message: '缺少考试批次号');
        }
        return ExamResultPage(batchNo: batchNo);
      },
    ),
    ModuleRoute(
      path: AppRoutes.softExamWrongBookRelative,
      name: 'wrongBook',
      builder: (BuildContext context, ModuleRouteContext routeContext) {
        final Map<String, String> query = routeContext.uri.queryParameters;
        return WrongBookPage(
          subjectCode: query['subjectCode'],
          subjectName: query['subjectName'],
        );
      },
    ),
    ModuleRoute(
      path: AppRoutes.softExamEssaysRelative,
      name: 'essays',
      builder: (BuildContext context, ModuleRouteContext routeContext) =>
          const EssayListPage(),
    ),
    ModuleRoute(
      path: AppRoutes.softExamKnowledgeChaptersRelative,
      name: 'knowledgeChapters',
      builder: (BuildContext context, ModuleRouteContext routeContext) {
        final Map<String, String> query = routeContext.uri.queryParameters;
        final String subjectCode = query['subjectCode']?.trim() ?? '';
        if (subjectCode.isEmpty) {
          return const _SeInvalidPage(title: '章节知识点', message: '缺少科目参数');
        }
        return KnowledgeChapterPage(
          subjectCode: subjectCode,
          subjectName: query['subjectName'],
        );
      },
    ),
    ModuleRoute(
      path: AppRoutes.softExamKnowledgeRelative,
      name: 'knowledge',
      builder: (BuildContext context, ModuleRouteContext routeContext) {
        final Map<String, String> query = routeContext.uri.queryParameters;
        final String subjectCode = query['subjectCode']?.trim() ?? '';
        if (subjectCode.isEmpty) {
          return const _SeInvalidPage(title: '知识点', message: '缺少科目参数');
        }
        return KnowledgePointPage(
          subjectCode: subjectCode,
          subjectName: query['subjectName'],
          chapterName: query['chapterName'],
        );
      },
    ),
  ];

  @override
  Future<void> registerServices(ServiceLocator locator) async {
    locator.registerLazySingleton<SoftExamApi>(
      (ServiceLocator locator) => SoftExamApiImpl(),
    );
    locator.registerLazySingleton<SoftExamRepository>(
      (ServiceLocator locator) => SoftExamRepository(
        api: locator.locate<SoftExamApi>(),
        auth: locator.locate<AuthService>(),
      ),
    );
    locator.registerSingleton<SoftExamSessionStore>(
      const SoftExamSessionStore(),
    );
    locator.registerSingleton<SoftExamSubjectStore>(
      const SoftExamSubjectStore(),
    );
  }
}

class _SeInvalidPage extends StatelessWidget {
  const _SeInvalidPage({required this.title, required this.message});

  final String title;
  final String message;

  @override
  Widget build(BuildContext context) {
    return AppPage(
      title: title,
      child: StateView(title: '链接已失效', message: message),
    );
  }
}
