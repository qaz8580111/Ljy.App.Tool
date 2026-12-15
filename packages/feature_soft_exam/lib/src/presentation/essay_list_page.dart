import 'package:app_core/app_core.dart';
import 'package:app_ui/app_ui.dart';
import 'package:business_api/business_api.dart';
import 'package:material_ui/material_ui.dart';

import '../data/models/soft_exam_enums.dart';
import '../data/models/soft_exam_models.dart';
import '../data/soft_exam_exceptions.dart';
import '../domain/soft_exam_repository.dart';
import '../utils/soft_exam_error.dart';
import '../utils/soft_exam_format.dart';
import '../utils/soft_exam_theme.dart';

/// 论文记录：草稿、已提交与已评分论文的分页列表。
class EssayListPage extends StatefulWidget {
  const EssayListPage({super.key});

  @override
  State<EssayListPage> createState() => _EssayListPageState();
}

class _EssayListPageState extends State<EssayListPage> {
  late final SoftExamRepository _repository;
  late final RouteService _router;

  int? _status;
  int _page = 1;
  int _pages = 0;
  bool _loading = true;
  bool _loadingMore = false;
  bool _needLogin = false;
  String? _error;
  List<SeEssayListItem> _items = <SeEssayListItem>[];

  @override
  void initState() {
    super.initState();
    _repository = ServiceLocator.instance.locate<SoftExamRepository>();
    _router = ServiceLocator.instance.locate<RouteService>();
    _load(reset: true);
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
      final SePaged<SeEssayListItem> paged = await _repository.getEssays(
        status: _status,
        page: reset ? 1 : _page + 1,
        pageSize: 10,
      );
      if (!mounted) return;
      setState(() {
        _pages = paged.pages;
        _page = reset ? 1 : _page + 1;
        _items = reset
            ? paged.rows
            : <SeEssayListItem>[..._items, ...paged.rows];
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

  Future<void> _goLogin() async {
    await _router.push(AppRoutes.login);
    if (mounted) await _load(reset: true);
  }

  void _changeStatus(int? status) {
    if (_status == status) return;
    setState(() => _status = status);
    _load(reset: true);
  }

  void _openEssay(SeEssayListItem item) {
    if (item.status == SeEssayStatus.reviewed) {
      _router.push(AppRoutes.softExamEssayDetail(item.id));
    } else {
      _router.push(AppRoutes.softExamEssayEditor(item.id));
    }
  }

  @override
  Widget build(BuildContext context) {
    if (_needLogin) {
      return AppPage(
        title: '论文记录',
        child: StateView(
          title: '登录后查看论文记录',
          message: '论文草稿与评阅结果需要账号鉴权。',
          actionLabel: '去登录',
          onAction: _goLogin,
        ),
      );
    }
    return AppPage(
      title: '论文记录',
      child: Column(
        children: <Widget>[
          _buildFilters(),
          Expanded(child: _buildBody()),
        ],
      ),
    );
  }

  Widget _buildFilters() {
    const List<(String, int?)> filters = <(String, int?)>[
      ('全部', null),
      ('草稿', SeEssayStatus.draft),
      ('已提交', SeEssayStatus.submitted),
      ('已评分', SeEssayStatus.reviewed),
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
          final (String label, int? value) = filters[index];
          final bool selected = _status == value;
          return GestureDetector(
            onTap: () => _changeStatus(value),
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
    if (_loading) return const StateView.loading(message: '正在加载论文记录…');
    if (_error != null && _items.isEmpty) {
      return StateView(
        type: AppStateType.error,
        title: '加载失败',
        message: _error,
        actionLabel: '重试',
        onAction: () => _load(reset: true),
      );
    }
    if (_items.isEmpty) {
      return StateView(
        title: '还没有论文记录',
        message: '完成论文练习并保存后，会在这里显示',
        actionLabel: '刷新',
        onAction: () => _load(reset: true),
      );
    }

    return ListView(
      padding: const EdgeInsets.fromLTRB(16, 4, 16, 24),
      children: <Widget>[
        for (final SeEssayListItem item in _items)
          AppCard(
            margin: const EdgeInsets.only(bottom: 10),
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 14),
            onTap: () => _openEssay(item),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[
                Row(
                  children: <Widget>[
                    Expanded(
                      child: Text(
                        item.title?.trim().isNotEmpty == true
                            ? item.title!
                            : '未命名论文',
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                          fontSize: 15,
                          fontWeight: FontWeight.w600,
                          color: SePalette.ink,
                        ),
                      ),
                    ),
                    const SizedBox(width: 8),
                    SeTag(
                      SeEssayStatus.label(item.status),
                      color: item.status == SeEssayStatus.reviewed
                          ? SePalette.success
                          : item.status == SeEssayStatus.submitted
                          ? SePalette.warning
                          : SePalette.subInk,
                    ),
                  ],
                ),
                const SizedBox(height: 8),
                Row(
                  children: <Widget>[
                    Text(
                      '${item.wordCount} 字',
                      style: const TextStyle(
                        fontSize: 12,
                        color: SePalette.subInk,
                      ),
                    ),
                    if (item.score != null) ...<Widget>[
                      const SizedBox(width: 12),
                      Text(
                        '${seFormatScore(item.score!)} 分',
                        style: const TextStyle(
                          fontSize: 12,
                          fontWeight: FontWeight.w600,
                          color: SePalette.success,
                        ),
                      ),
                    ],
                    const Spacer(),
                    Text(
                      seFormatTime(item.updatedAt ?? item.createdAt),
                      style: const TextStyle(
                        fontSize: 11,
                        color: SePalette.subInk,
                      ),
                    ),
                    const Icon(
                      Icons.chevron_right_rounded,
                      size: 18,
                      color: SePalette.subInk,
                    ),
                  ],
                ),
              ],
            ),
          ),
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
}
