import 'package:business_api/business_api.dart';

import 'models/soft_exam_knowledge_models.dart';
import 'models/soft_exam_models.dart';
import 'soft_exam_api.dart';
import 'soft_exam_api_client.dart';
import 'soft_exam_exceptions.dart';
import 'soft_exam_json.dart';

class SoftExamApiImpl implements SoftExamApi {
  SoftExamApiImpl({SoftExamApiClient? client})
    : _client = client ?? SoftExamApiClient();

  static const String _prefixKey = 'SOFT_EXAM_API_PREFIX';
  static final String _prefix = requireApiRoutePrefix(
    _prefixKey,
    const String.fromEnvironment(_prefixKey),
    (message) => SoftExamApiException(0, message),
  );

  final SoftExamApiClient _client;

  @override
  Future<List<SeSubject>> getSubjects() async {
    final Object? data = await _client.get('$_prefix/GetSubjectList');
    return <SeSubject>[
      for (final Map<String, dynamic> item in seAsMapList(data))
        SeSubject.fromJson(item),
    ];
  }

  @override
  Future<List<SeModule>> getModules(String subjectCode) async {
    final Object? data = await _client.get(
      '$_prefix/GetModuleList',
      query: <String, String>{'subjectCode': subjectCode},
    );
    return <SeModule>[
      for (final Map<String, dynamic> item in seAsMapList(data))
        SeModule.fromJson(item),
    ];
  }

  @override
  Future<List<SePracticeModeItem>> getPracticeModes() async {
    final Object? data = await _client.get('$_prefix/GetPracticeModeList');
    return <SePracticeModeItem>[
      for (final Map<String, dynamic> item in seAsMapList(data))
        SePracticeModeItem.fromJson(item),
    ];
  }

  @override
  Future<SeQuestion?> getQuestionDetail(
    int questionId, {
    bool withAnswer = true,
    bool withChildren = true,
  }) async {
    try {
      // 服务端只接受 POST；参数同时放 query 与 body，兼容两种绑定方式。
      final Object? data = await _client.post(
        '$_prefix/GetQuestionDetail',
        query: <String, String>{
          'id': '$questionId',
          'withAnswer': '$withAnswer',
          'withChildren': '$withChildren',
        },
        body: <String, Object?>{
          'id': questionId,
          'withAnswer': withAnswer,
          'withChildren': withChildren,
        },
      );
      final Map<String, dynamic>? map = seAsMap(data);
      return map == null ? null : SeQuestion.fromJson(map);
    } on SoftExamApiException catch (error) {
      if (error.code == 404) return null;
      rethrow;
    }
  }

  @override
  Future<SePracticeResult> startPractice({
    required String userId,
    required String subjectCode,
    required int practiceMode,
    int? questionCount,
    String? moduleCode,
    int? parentId,
  }) async {
    final Object? data = await _client.post(
      '$_prefix/StartPractice',
      body: <String, Object?>{
        'userId': userId,
        'subjectCode': subjectCode,
        'practiceMode': practiceMode,
        if (questionCount != null && questionCount > 0)
          'questionCount': questionCount,
        if (moduleCode != null && moduleCode.isNotEmpty)
          'moduleCode': moduleCode,
        'parentId': ?parentId,
      },
    );
    final Map<String, dynamic>? map = seAsMap(data);
    if (map == null) throw const SoftExamParseException();
    return SePracticeResult.fromJson(map);
  }

  @override
  Future<SeNextQuestionResult> getNextQuestion({
    required String userId,
    required String batchNo,
    required int index,
  }) async {
    // 该接口虽为查询语义，但服务端只接受 POST；参数同时放在 query 与 body，
    // 兼容 [FromQuery] 与 [FromBody] 两种绑定方式。
    final Object? data = await _client.post(
      '$_prefix/GetNextQuestion',
      query: <String, String>{
        'userId': userId,
        'batchNo': batchNo,
        'index': '$index',
      },
      body: <String, Object?>{
        'userId': userId,
        'batchNo': batchNo,
        'index': index,
      },
    );
    final Map<String, dynamic>? map = seAsMap(data);
    if (map == null) throw const SoftExamParseException();
    return SeNextQuestionResult.fromJson(map);
  }

  @override
  Future<SeSubmitAnswerResult?> submitAnswer({
    required String userId,
    required String batchNo,
    required int questionId,
    required int practiceMode,
    required String userAnswer,
  }) async {
    final Object? data = await _client.post(
      '$_prefix/SubmitAnswer',
      body: <String, Object?>{
        'userId': userId,
        'batchNo': batchNo,
        'questionId': questionId,
        'practiceMode': practiceMode,
        'userAnswer': userAnswer,
      },
    );
    final Map<String, dynamic>? map = seAsMap(data);
    return map == null ? null : SeSubmitAnswerResult.fromJson(map);
  }

  @override
  Future<SeExamResult> submitExam({
    required String userId,
    required String batchNo,
  }) async {
    final Object? data = await _client.post(
      '$_prefix/SubmitExam',
      body: <String, Object?>{'userId': userId, 'batchNo': batchNo},
    );
    final Map<String, dynamic>? map = seAsMap(data);
    if (map == null) throw const SoftExamParseException();
    return SeExamResult.fromJson(map);
  }

  @override
  Future<SeExamResult> getExamResult({
    required String userId,
    required String batchNo,
  }) async {
    // 服务端只接受 POST；参数同时放 query 与 body，兼容两种绑定方式。
    final Object? data = await _client.post(
      '$_prefix/GetExamResult',
      query: <String, String>{'userId': userId, 'batchNo': batchNo},
      body: <String, Object?>{'userId': userId, 'batchNo': batchNo},
    );
    final Map<String, dynamic>? map = seAsMap(data);
    if (map == null) throw const SoftExamParseException();
    return SeExamResult.fromJson(map);
  }

  @override
  Future<SePaged<SeWrongQuestion>> getWrongQuestions({
    required String userId,
    String? subjectCode,
    bool? isMastered,
    int page = 1,
    int pageSize = 10,
  }) async {
    // 服务端分页接口只接受 POST；参数同时放 query 与 body，兼容两种绑定方式。
    final Object? data = await _client.post(
      '$_prefix/GetWrongQuestionList',
      query: <String, String>{
        'userId': userId,
        'page': '$page',
        'pageSize': '$pageSize',
        if (subjectCode != null && subjectCode.isNotEmpty)
          'subjectCode': subjectCode,
        if (isMastered != null) 'isMastered': '$isMastered',
      },
      body: <String, Object?>{
        'userId': userId,
        'page': page,
        'pageSize': pageSize,
        'subjectCode': ?subjectCode,
        'isMastered': ?isMastered,
      },
    );
    final Map<String, dynamic>? map = seAsMap(data);
    if (map == null) return SePaged.empty<SeWrongQuestion>();
    return SePaged<SeWrongQuestion>.fromJson(
      map,
      SeWrongQuestion.fromJson,
    );
  }

  @override
  Future<bool> operateWrongQuestion({
    required String userId,
    required int questionId,
    required int operateType,
  }) async {
    final Object? data = await _client.post(
      '$_prefix/OperateWrongQuestion',
      body: <String, Object?>{
        'userId': userId,
        'questionId': questionId,
        'operateType': operateType,
      },
    );
    return seAsBool(data, fallback: true);
  }

  @override
  Future<int> saveEssay({
    required String userId,
    required int questionId,
    required String title,
    required String abstractText,
    required String content,
    required int status,
    int? id,
    String? batchNo,
  }) async {
    final Object? data = await _client.post(
      '$_prefix/SaveEssay',
      body: <String, Object?>{
        'userId': userId,
        'questionId': questionId,
        'title': title,
        'abstract': abstractText,
        'content': content,
        'status': status,
        'id': ?id,
        if (batchNo != null && batchNo.isNotEmpty) 'batchNo': batchNo,
      },
    );
    return seAsInt(data);
  }

  @override
  Future<SePaged<SeEssayListItem>> getEssays({
    required String userId,
    int? status,
    int page = 1,
    int pageSize = 10,
  }) async {
    // 服务端分页接口只接受 POST；参数同时放 query 与 body，兼容两种绑定方式。
    final Object? data = await _client.post(
      '$_prefix/GetEssayList',
      query: <String, String>{
        'userId': userId,
        'page': '$page',
        'pageSize': '$pageSize',
        if (status != null) 'status': '$status',
      },
      body: <String, Object?>{
        'userId': userId,
        'page': page,
        'pageSize': pageSize,
        'status': ?status,
      },
    );
    final Map<String, dynamic>? map = seAsMap(data);
    if (map == null) return SePaged.empty<SeEssayListItem>();
    return SePaged<SeEssayListItem>.fromJson(
      map,
      SeEssayListItem.fromJson,
    );
  }

  @override
  Future<SeEssayDetail?> getEssayDetail({
    required int id,
    required String userId,
  }) async {
    try {
      // 服务端只接受 POST；参数同时放 query 与 body，兼容两种绑定方式。
      final Object? data = await _client.post(
        '$_prefix/GetEssayDetail',
        query: <String, String>{'id': '$id', 'userId': userId},
        body: <String, Object?>{'id': id, 'userId': userId},
      );
      final Map<String, dynamic>? map = seAsMap(data);
      return map == null ? null : SeEssayDetail.fromJson(map);
    } on SoftExamApiException catch (error) {
      if (error.code == 404) return null;
      rethrow;
    }
  }

  @override
  Future<List<SeKnowledgeChapter>> getKnowledgeChapters(
    String subjectCode,
  ) async {
    final Object? data = await _client.get(
      '$_prefix/GetKnowledgeChapterList',
      query: <String, String>{'subjectCode': subjectCode},
    );
    return <SeKnowledgeChapter>[
      for (final Map<String, dynamic> item in seAsMapList(data))
        SeKnowledgeChapter.fromJson(item),
    ];
  }

  @override
  Future<SeKnowledgePointRandomResult> getRandomKnowledgePoint({
    required String subjectCode,
    String? chapterName,
    int? pointType,
    int? seed,
    int index = 0,
  }) async {
    // 知识点接口文档约定请求体为 PascalCase，与其他接口的 camelCase 不同。
    final Object? data = await _client.post(
      '$_prefix/GetRandomKnowledgePoint',
      body: <String, Object?>{
        'SubjectCode': subjectCode,
        'ChapterName': chapterName,
        'PointType': pointType,
        'Seed': seed,
        'Index': index,
      },
    );
    final Map<String, dynamic>? map = seAsMap(data);
    if (map == null) throw const SoftExamParseException();
    return SeKnowledgePointRandomResult.fromJson(map);
  }
}
