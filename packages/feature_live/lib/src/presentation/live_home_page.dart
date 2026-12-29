import 'package:app_core/app_core.dart';
import 'package:app_ui/app_ui.dart';
import 'package:business_api/business_api.dart';
import 'package:material_ui/material_ui.dart';

import '../data/session/live_session_store.dart';
import '../domain/entities/live_match.dart';
import '../domain/entities/live_source_option.dart';
import '../domain/repositories/live_site_repository.dart';
import '../domain/repositories/live_source_options_repository.dart';
import '../domain/repositories/live_stream_repository.dart';
import '../utils/live_theme.dart';
import 'live_home_controller.dart';
import 'widgets/match_tile.dart';
import 'widgets/source_dropdown_bar.dart';

/// 直播首页：直播源下拉（后台字典）→ 场次列表 → 进入线路聚合。
class LiveHomePage extends StatefulWidget {
  const LiveHomePage({super.key});

  @override
  State<LiveHomePage> createState() => _LiveHomePageState();
}

class _LiveHomePageState extends State<LiveHomePage> {
  late final LiveHomeController _controller;
  late final RouteService _router;
  late final LiveSessionStore _store;

  @override
  void initState() {
    super.initState();
    final ServiceLocator locator = ServiceLocator.instance;
    _router = locator.locate<RouteService>();
    _store = locator.locate<LiveSessionStore>();
    _controller = LiveHomeController(
      repository: locator.locate<LiveStreamRepository>(),
      siteRepository: locator.locate<LiveSiteRepository>(),
      sourceOptionsRepository: locator.locate<LiveSourceOptionsRepository>(),
    )..addListener(_onChanged);
    _controller.init();
  }

  @override
  void dispose() {
    _controller
      ..removeListener(_onChanged)
      ..dispose();
    super.dispose();
  }

  void _onChanged() {
    if (!mounted) return;
    setState(() {});
  }

  void _selectSource(LiveSourceOption option) {
    FocusScope.of(context).unfocus();
    _controller.selectSource(option);
  }

  void _openMatch(LiveMatch match) {
    _store.setMatch(match);
    _router.push<void>(
      AppRoutes.liveSources(matchUrl: match.detailUrl, title: match.title),
    );
  }

  Future<void> _openFilterSheet() async {
    await showModalBottomSheet<void>(
      context: context,
      backgroundColor: Colors.white,
      isScrollControlled: true,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
      ),
      builder: (BuildContext context) => _TeamFilterSheet(controller: _controller),
    );
    if (mounted) setState(() {});
  }

  @override
  Widget build(BuildContext context) {
    return AppPage(
      title: '直播',
      backgroundColor: LiveColors.bg,
      navigationBarColor: Colors.white,
      actions: <Widget>[
        IconButton(
          tooltip: '收藏球队',
          onPressed: _openFilterSheet,
          icon: const Icon(
            Icons.star_border_rounded,
            size: 22,
            color: LiveColors.textMain,
          ),
        ),
      ],
      child: _buildBody(),
    );
  }

  Widget _buildBody() {
    final List<LiveMatch> visible = _controller.visibleMatches;
    return RefreshIndicator(
      onRefresh: _controller.refresh,
      color: LiveColors.primary,
      child: ListView(
        padding: const EdgeInsets.fromLTRB(16, 12, 16, 28),
        physics: const AlwaysScrollableScrollPhysics(),
        children: <Widget>[
          SourceDropdownBar(
            options: _controller.sourceOptions,
            selected: _controller.selectedOption,
            optionsLoading: _controller.optionsLoading,
            busy: _controller.loading,
            error: _controller.optionsError,
            onSelected: _selectSource,
            onRetry: _controller.loadSourceOptions,
          ),
          const SizedBox(height: 18),
          ..._buildContent(visible),
        ],
      ),
    );
  }

  List<Widget> _buildContent(List<LiveMatch> visible) {
    if (_controller.optionsLoading && _controller.sourceOptions.isEmpty) {
      return const <Widget>[
        SizedBox(
          height: 240,
          child: StateView.loading(message: '正在加载直播源…'),
        ),
      ];
    }
    if (_controller.optionsError != null &&
        _controller.sourceOptions.isEmpty) {
      return <Widget>[
        SizedBox(
          height: 260,
          child: StateView(
            type: AppStateType.error,
            title: '直播源加载失败',
            message: _controller.optionsError,
            actionLabel: '重试',
            onAction: _controller.loadSourceOptions,
          ),
        ),
      ];
    }
    if (_controller.loading && _controller.matches.isEmpty) {
      return const <Widget>[
        SizedBox(
          height: 240,
          child: StateView.loading(message: '正在抓取场次…'),
        ),
      ];
    }
    if (_controller.error != null && _controller.matches.isEmpty) {
      return <Widget>[
        SizedBox(
          height: 260,
          child: StateView(
            type: AppStateType.error,
            title: '未抓到场次',
            message: _controller.error,
            actionLabel: '重试',
            onAction: () => _controller.fetch(
              _controller.currentInput,
              remember: false,
            ),
          ),
        ),
      ];
    }
    if (_controller.matches.isEmpty) {
      return const <Widget>[
        SizedBox(
          height: 260,
          child: StateView(
            title: '选择直播源开始抓取',
            message: '从上方下拉选择一个直播源，将自动抓取可观看的场次',
          ),
        ),
      ];
    }
    if (visible.isEmpty) {
      return <Widget>[
        SizedBox(
          height: 220,
          child: StateView(
            title: '收藏球队暂无场次',
            message: '可以换一个站点，或关闭「只看收藏」查看全部场次',
            actionLabel: '查看全部',
            onAction: () => _controller.setOnlyFavorites(false),
          ),
        ),
      ];
    }
    return <Widget>[
      SectionHeader(
        title: '场次（${visible.length}）',
        trailing: _buildFilterTrailing(),
      ),
      ...visible.map(
        (LiveMatch match) => MatchTile(
          key: ValueKey<String>(match.key),
          match: match,
          onTap: () => _openMatch(match),
        ),
      ),
    ];
  }

  Widget? _buildFilterTrailing() {
    if (_controller.favoriteTeams.isEmpty) return null;
    final bool active = _controller.onlyFavorites;
    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTap: () => _controller.setOnlyFavorites(!active),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: <Widget>[
          Icon(
            active ? Icons.star_rounded : Icons.star_border_rounded,
            size: 16,
            color: active ? LiveColors.warning : LiveColors.textSub,
          ),
          const SizedBox(width: 3),
          Text(
            '只看收藏',
            style: TextStyle(
              fontSize: 12,
              fontWeight: FontWeight.w600,
              color: active ? LiveColors.warning : LiveColors.textSub,
            ),
          ),
        ],
      ),
    );
  }
}

/// 收藏球队关键词设置：按标题包含关系过滤场次。
class _TeamFilterSheet extends StatefulWidget {
  const _TeamFilterSheet({required this.controller});

  final LiveHomeController controller;

  @override
  State<_TeamFilterSheet> createState() => _TeamFilterSheetState();
}

class _TeamFilterSheetState extends State<_TeamFilterSheet> {
  final TextEditingController _teamController = TextEditingController();

  @override
  void dispose() {
    _teamController.dispose();
    super.dispose();
  }

  Future<void> _add() async {
    final String keyword = _teamController.text.trim();
    if (keyword.isEmpty) return;
    await widget.controller.addFavoriteTeam(keyword);
    _teamController.clear();
    if (mounted) setState(() {});
  }

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: EdgeInsets.fromLTRB(
        16,
        14,
        16,
        MediaQuery.viewInsetsOf(context).bottom + 20,
      ),
      child: ListenableBuilder(
        listenable: widget.controller,
        builder: (BuildContext context, Widget? _) {
          final List<String> teams = widget.controller.favoriteTeams;
          return Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: <Widget>[
              Row(
                children: <Widget>[
                  const Expanded(
                    child: Text(
                      '收藏球队',
                      style: TextStyle(
                        fontSize: 17,
                        fontWeight: FontWeight.w600,
                        color: LiveColors.textMain,
                      ),
                    ),
                  ),
                  GestureDetector(
                    behavior: HitTestBehavior.opaque,
                    onTap: () => Navigator.of(context).pop(),
                    child: const Padding(
                      padding: EdgeInsets.all(6),
                      child: Text(
                        '完成',
                        style: TextStyle(
                          fontSize: 15,
                          fontWeight: FontWeight.w600,
                          color: LiveColors.primary,
                        ),
                      ),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 6),
              const Text(
                '场次标题包含任一关键词时，可在首页一键只看收藏场次',
                style: TextStyle(fontSize: 12, color: LiveColors.textSub),
              ),
              const SizedBox(height: 12),
              Row(
                children: <Widget>[
                  Expanded(
                    child: Container(
                      padding: const EdgeInsets.symmetric(horizontal: 12),
                      decoration: BoxDecoration(
                        color: LiveColors.fieldBg,
                        borderRadius: BorderRadius.circular(
                          LiveSize.radiusField,
                        ),
                        border: Border.all(color: LiveColors.divider),
                      ),
                      child: TextField(
                        controller: _teamController,
                        textInputAction: TextInputAction.done,
                        style: const TextStyle(
                          fontSize: 14,
                          color: LiveColors.textMain,
                        ),
                        decoration: const InputDecoration(
                          hintText: '输入球队关键词，如 湖人、勇士',
                          hintStyle: TextStyle(
                            fontSize: 14,
                            color: LiveColors.textHint,
                          ),
                          border: InputBorder.none,
                          isDense: true,
                          contentPadding: EdgeInsets.symmetric(vertical: 11),
                        ),
                        onSubmitted: (_) => _add(),
                      ),
                    ),
                  ),
                  const SizedBox(width: 10),
                  FilledButton(
                    onPressed: _add,
                    style: FilledButton.styleFrom(
                      backgroundColor: LiveColors.primary,
                      minimumSize: const Size(64, 42),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(10),
                      ),
                    ),
                    child: const Text('添加'),
                  ),
                ],
              ),
              if (teams.isNotEmpty) ...<Widget>[
                const SizedBox(height: 14),
                Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  children: teams
                      .map(
                        (String team) => InputChip(
                          label: Text(
                            team,
                            style: const TextStyle(
                              fontSize: 13,
                              color: LiveColors.textMain,
                            ),
                          ),
                          backgroundColor: LiveColors.fieldBg,
                          side: const BorderSide(color: LiveColors.divider),
                          deleteIconColor: LiveColors.textSub,
                          onDeleted: () {
                            widget.controller.removeFavoriteTeam(team);
                            setState(() {});
                          },
                        ),
                      )
                      .toList(growable: false),
                ),
              ],
            ],
          );
        },
      ),
    );
  }
}
