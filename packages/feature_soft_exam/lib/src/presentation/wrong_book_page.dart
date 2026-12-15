import 'package:app_core/app_core.dart';
import 'package:app_ui/app_ui.dart';
import 'package:business_api/business_api.dart';
import 'package:material_ui/material_ui.dart';

import '../data/models/soft_exam_enums.dart';
import '../data/models/soft_exam_models.dart';
import '../data/soft_exam_exceptions.dart';
import '../domain/soft_exam_repository.dart';
import '../utils/soft_exam_error.dart';
import '../utils/soft_exam_theme.dart';
import '../utils/soft_exam_toast.dart';
import 'widgets/se_solution_sheet.dart';

/// 错题本：分页浏览、解析回看、标记掌握与移出错题本。
class WrongBookPage extends StatefulWidget {
  const WrongBookPage({super.key, this.subjectCode, this.subjectName});

  final String? subjectCode;
  final String? subjectName;

  @override
  State<WrongBookPage> createState() => _WrongBookPageState();
}

class _WrongBookPageState extends State<WrongBookPage> {
  late final SoftExamRepository _repository;
  late final RouteService _router;

  bool? _mastered;
  int _page = 1;
  int _pages = 0;
  bool _loading = true;
  bool _loadingMore = false;
  bool _operating = false;
  bool _needLogin = false;
  String? _error;
  List<SeWrongQuestion> _items = <SeWrongQuestion>[];

  @override
  void initState() {
    super.initState();
    _repository = ServiceLocator.instance.locate<SoftExamRepository>();
    _router = ServiceLocator.instance.locate<RouteService>();
    _load(reset: true);
  }

  @override
  void didUpdateWidget(covariant WrongBookPage oldWidget) {
    super.didUpdateWidget(oldWidget);
    // 首页切换科目后同步刷新，避免 tab 内看到上一个科目的错题。
    if (oldWidget.subjectCode != widget.subjectCode) {
      _load(reset: true);
    }
  }

  Future<void> _load({required bool reset}) async {
    if (reset) {
      setState(() {
        _loading = true;
        _error = null;
        _needLogin = false;
        _page = 1;
      });
    } else {
      if (_loadingMore || _page >= _pages) return;
      setState(() => _loadingMore = true);
    }

    try {
      final SePaged<SeWrongQuestion> paged = await _repository.getWrongQuestions(
        subjectCode: widget.subjectCode,
        isMastered: _mastered,
        page: reset ? 1 : _page + 1,
        pageSize: 10,
      );
      if (!mounted) return;
      setState(() {
        _pages = paged.pages;
        _page = reset ? 1 : _page + 1;
        _items = reset
            ? paged.rows
            : <SeWrongQuestion>[..._items, ...paged.rows];
        _loading = false;
        _loadingMore = false;
      });
    } on SoftExamNotLoggedInException {
      if (!mounted) return;
      setState(() {
        _needLogin = true;
        _loading = false;
        _loadingMore = false;
      });
    } on Object catch (error) {
      if (!mounted) return;
      setState(() {
        _error = seErrorText(error);
        _loading = false;
        _loadingMore = false;
      });
    }
  }

  void _changeFilter(bool? mastered) {
    if (_mastered == mastered) return;
    setState(() => _mastered = mastered);
    _load(reset: true);
  }

  Future<void> _viewSolution(SeWrongQuestion item) async {
    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.white,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
      ),
      builder: (BuildContext context) => _SolutionLoader(
        repository: _repository,
        questionId: item.questionId,
      ),
    );
  }

  Future<void> _markMastered(SeWrongQuestion item) async {
    await _operate(
      item,
      SeWrongOperate.mastered,
      successText: '已标记为掌握',
    );
  }

  Future<void> _remove(SeWrongQuestion item) async {
    final bool? confirmed = await showDialog<bool>(
      context: context,
      builder: (BuildContext context) => AlertDialog(
        title: const Text('移出错题本'),
        content: const Text('移出后将不再出现在错题本中，确定继续吗？'),
        actions: <Widget>[
          TextButton(
            onPressed: () => Navigator.of(context).pop(false),
            child: const Text('取消'),
          ),
          TextButton(
            onPressed: () => Navigator.of(context).pop(true),
            child: const Text('移出'),
          ),
        ],
      ),
    );
    if (confirmed != true) return;
    await _operate(item, SeWrongOperate.remove, successText: '已移出错题本');
  }

  Future<void> _operate(
    SeWrongQuestion item,
    int operateType, {
    required String successText,
  }) async {
    if (_operating) return;
    setState(() => _operating = true);
    try {
      final bool ok = await _repository.operateWrongQuestion(
        questionId: item.questionId,
        operateType: operateType,
      );
      if (!mounted) return;
      if (!ok) {
        seToast(context, '操作失败，请稍后重试');
        return;
      }
      seToast(context, successText, success: true);
      await _load(reset: true);
    } on Object catch (error) {
      if (mounted) seToast(context, seErrorText(error));
    } finally {
      if (mounted) setState(() => _operating = false);
    }
  }

  void _startReview() {
    final String? subjectCode = widget.subjectCode;
    if (subjectCode == null || subjectCode.isEmpty) return;
    _router.push(
      AppRoutes.softExamPractice(
        subjectCode: subjectCode,
        subjectName: widget.subjectName,
        mode: SePracticeMode.wrongReview,
        count: 10,
      ),
    );
  }

  Future<void> _goLogin() async {
    await _router.push(AppRoutes.login);
    if (mounted) await _load(reset: true);
  }

  @override
  Widget build(BuildContext context) {
    if (_needLogin) {
      return AppPage(
        title: '错题本',
        child: StateView(
          title: '登录后查看错题本',
          message: '错题记录与掌握状态需要账号鉴权。',
          actionLabel: '去登录',
          onAction: _goLogin,
        ),
      );
    }
    final bool canReview =
        widget.subjectCode != null && widget.subjectCode!.isNotEmpty;
    return AppPage(
      title: '错题本',
      actions: <Widget>[
        if (canReview)
          TextButton(
            onPressed: _startReview,
            style: TextButton.styleFrom(
              foregroundColor: SePalette.primary,
              padding: const EdgeInsets.symmetric(horizontal: 8),
              minimumSize: const Size(40, 32),
            ),
            child: const Text('重温', style: TextStyle(fontSize: 15)),
          ),
      ],
      child: Column(
        children: <Widget>[
          if (widget.subjectName != null && widget.subjectName!.isNotEmpty)
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 12, 16, 0),
              child: Row(
                children: <Widget>[
                  const Icon(
                    Icons.workspace_premium_outlined,
                    size: 16,
                    color: SePalette.primary,
                  ),
                  const SizedBox(width: 6),
                  Text(
                    widget.subjectName!,
                    style: const TextStyle(
                      fontSize: 13,
                      fontWeight: FontWeight.w600,
                      color: SePalette.ink,
                    ),
                  ),
                ],
              ),
            ),
          _buildFilters(),
          Expanded(child: _buildBody()),
        ],
      ),
    );
  }

  Widget _buildFilters() {
    const List<(String, bool?)> filters = <(String, bool?)>[
      ('全部', null),
      ('未掌握', false),
      ('已掌握', true),
    ];
    return SizedBox(
      height: 52,
      child: ListView.separated(
        scrollDirection: Axis.horizontal,
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
        itemCount: filters.length,
        separatorBuilder: (BuildContext context, int index) =>
            const SizedBox(width: 8),
        itemBuilder: (BuildContext context, int index) {
          final (String label, bool? value) = filters[index];
          final bool selected = _mastered == value;
          return GestureDetector(
            onTap: () => _changeFilter(value),
            child: Container(
              alignment: Alignment.center,
              padding: const EdgeInsets.symmetric(horizontal: 14),
              decoration: BoxDecoration(
                color: selected ? SePalette.primary : Colors.white,
                borderRadius: BorderRadius.circular(16),
                border: Border.all(
                  color: selected ? SePalette.primary : SePalette.line,
                ),
              ),
              child: Text(
                label,
                style: TextStyle(
                  fontSize: 13,
                  fontWeight: selected ? FontWeight.w600 : FontWeight.w400,
                  color: selected ? Colors.white : SePalette.subInk,
                ),
              ),
            ),
          );
        },
      ),
    );
  }

  Widget _buildBody() {
    if (_loading) return const StateView.loading(message: '正在加载错题…');
    if (_error != null && _items.isEmpty) {
      return StateView(
        type: AppStateType.error,
        title: '错题加载失败',
        message: _error,
        actionLabel: '重试',
        onAction: () => _load(reset: true),
      );
    }
    if (_items.isEmpty) {
      return StateView(
        title: '暂无错题',
        message: '练习中答错的题目会自动收录到这里',
        actionLabel: '刷新',
        onAction: () => _load(reset: true),
      );
    }

    return ListView(
      padding: const EdgeInsets.fromLTRB(16, 4, 16, 24),
      children: <Widget>[
        for (final SeWrongQuestion item in _items) _buildItem(item),
        if (_page < _pages)
          Padding(
            padding: const EdgeInsets.only(top: 6),
            child: OutlinedButton(
              onPressed: _loadingMore ? null : () => _load(reset: false),
              style: OutlinedButton.styleFrom(
                minimumSize: const Size.fromHeight(44),
                side: const BorderSide(color: SePalette.line),
                foregroundColor: SePalette.ink,
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(12),
                ),
              ),
              child: _loadingMore
                  ? const SizedBox(
                      width: 16,
                      height: 16,
                      child: CircularProgressIndicator(strokeWidth: 2),
                    )
                  : const Text('加载更多'),
            ),
          ),
      ],
    );
  }

  Widget _buildItem(SeWrongQuestion item) {
    return AppCard(
      margin: const EdgeInsets.only(bottom: 10),
      padding: const EdgeInsets.fromLTRB(14, 14, 14, 6),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Text(
            item.stemPreview.isEmpty ? '第 ${item.questionId} 题' : item.stemPreview,
            maxLines: 3,
            overflow: TextOverflow.ellipsis,
            style: const TextStyle(
              fontSize: 14,
              height: 1.55,
              color: SePalette.ink,
            ),
          ),
          const SizedBox(height: 8),
          Wrap(
            spacing: 6,
            runSpacing: 6,
            children: <Widget>[
              SeTag(
                SeQuestionType.label(item.questionType),
                color: SePalette.primary,
              ),
              if ((item.moduleName ?? '').isNotEmpty)
                SeTag(item.moduleName!, color: SePalette.subInk),
              SeTag('错 ${item.wrongCount} 次', color: SePalette.warning),
              if (item.isMastered)
                SeTag('已掌握', color: SePalette.success),
            ],
          ),
          const SizedBox(height: 4),
          Row(
            children: <Widget>[
              TextButton(
                onPressed: () => _viewSolution(item),
                style: TextButton.styleFrom(
                  foregroundColor: SePalette.primary,
                  padding: const EdgeInsets.symmetric(horizontal: 6),
                  minimumSize: const Size(0, 34),
                ),
                child: const Text('查看解析'),
              ),
              const Spacer(),
              if (!item.isMastered)
                TextButton(
                  onPressed: _operating ? null : () => _markMastered(item),
                  style: TextButton.styleFrom(
                    foregroundColor: SePalette.success,
                    padding: const EdgeInsets.symmetric(horizontal: 6),
                    minimumSize: const Size(0, 34),
                  ),
                  child: const Text('标记掌握'),
                ),
              TextButton(
                onPressed: _operating ? null : () => _remove(item),
                style: TextButton.styleFrom(
                  foregroundColor: SePalette.subInk,
                  padding: const EdgeInsets.symmetric(horizontal: 6),
                  minimumSize: const Size(0, 34),
                ),
                child: const Text('移出'),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

/// 解析弹层：按需拉取题目详情，复用统一的解析面板。
class _SolutionLoader extends StatefulWidget {
  const _SolutionLoader({required this.repository, required this.questionId});

  final SoftExamRepository repository;
  final int questionId;

  @override
  State<_SolutionLoader> createState() => _SolutionLoaderState();
}

class _SolutionLoaderState extends State<_SolutionLoader> {
  bool _loading = true;
  String? _error;
  SeQuestion? _question;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final SeQuestion? question = await widget.repository.getQuestionDetail(
        widget.questionId,
      );
      if (!mounted) return;
      setState(() {
        _question = question;
        _loading = false;
        if (question == null) _error = '题目不存在或已下架';
      });
    } on Object catch (error) {
      if (!mounted) return;
      setState(() {
        _error = seErrorText(error);
        _loading = false;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final SeQuestion? question = _question;
    if (!_loading && question != null) {
      return SeSolutionSheet(question: question);
    }
    return SafeArea(
      top: false,
      child: SizedBox(
        height: MediaQuery.sizeOf(context).height * 0.5,
        child: _buildBody(),
      ),
    );
  }

  Widget _buildBody() {
    if (_loading) return const StateView.loading(message: '正在加载解析…');
    final SeQuestion? question = _question;
    if (question == null) {
      return StateView(
        type: AppStateType.error,
        title: '解析加载失败',
        message: _error,
        actionLabel: '重试',
        onAction: _load,
      );
    }
    return ListView(
      padding: const EdgeInsets.fromLTRB(16, 8, 16, 24),
      children: <Widget>[SeSolutionSheet(question: question)],
    );
  }
}
