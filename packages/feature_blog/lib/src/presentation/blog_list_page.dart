import 'package:app_core/app_core.dart';
import 'package:app_ui/app_ui.dart';
import 'package:business_api/business_api.dart';
import 'package:material_ui/material_ui.dart';

import '../data/models/blog_models.dart';
import '../domain/blog_repository.dart';
import 'blog_list_controller.dart';
import 'widgets/blog_list_card.dart';

/// 业务列表：内容类支持搜索，分类类点击即进入编辑。
class BlogListPage extends StatefulWidget {
  const BlogListPage({super.key, required this.kind});

  final BlogModuleKind kind;

  @override
  State<BlogListPage> createState() => _BlogListPageState();
}

class _BlogListPageState extends State<BlogListPage> {
  late final BlogListController _controller;
  late final ScrollController _scrollController;
  late final TextEditingController _searchController;
  late final RouteService _route;

  String? _token;

  @override
  void initState() {
    super.initState();
    final ServiceLocator locator = ServiceLocator.instance;
    _route = locator.locate<RouteService>();
    _token = locator.locate<AuthService>().userId;
    _controller = BlogListController(
      repository: locator.locate<BlogRepository>(),
      kind: widget.kind,
      token: _token,
    );
    _scrollController = ScrollController()..addListener(_onScroll);
    _searchController = TextEditingController()
      ..addListener(() => setState(() {}));
    _controller.refresh();
  }

  @override
  void dispose() {
    _controller.dispose();
    _scrollController.dispose();
    _searchController.dispose();
    super.dispose();
  }

  void _onScroll() {
    if (!_scrollController.hasClients) return;
    final ScrollPosition position = _scrollController.position;
    if (position.pixels >= position.maxScrollExtent - 200) {
      _loadMore();
    }
  }

  Future<void> _loadMore() async {
    final String? message = await _controller.loadMore();
    if (!mounted || message == null) return;
    _toast(message);
  }

  Future<void> _submitSearch() async {
    await _controller.search(_searchController.text);
  }

  void _toast(String message) {
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(
        SnackBar(
          content: Text(message),
          behavior: SnackBarBehavior.floating,
          duration: const Duration(milliseconds: 1800),
        ),
      );
  }

  @override
  Widget build(BuildContext context) {
    final AuthService auth = ServiceLocator.instance.locate<AuthService>();
    return StreamBuilder<String?>(
      stream: auth.changes,
      initialData: auth.userId,
      builder: (BuildContext context, AsyncSnapshot<String?> snapshot) {
        final bool loggedIn = snapshot.data != null;
        return AppPage(
          title: widget.kind.isType ? '${widget.kind.label}管理' : widget.kind.label,
          child: Stack(
            children: <Widget>[
              Column(
                children: <Widget>[
                  if (widget.kind.isContent) _buildSearchBar(),
                  Expanded(
                    child: AnimatedBuilder(
                      animation: _controller,
                      builder: (BuildContext context, Widget? child) =>
                          _buildList(),
                    ),
                  ),
                ],
              ),
              if (loggedIn)
                Positioned(
                  right: 18,
                  bottom: 26,
                  child: Material(
                    color: const Color(0xFF2F6BFF),
                    shape: const CircleBorder(),
                    elevation: 3,
                    child: InkWell(
                      customBorder: const CircleBorder(),
                      onTap: _openCreate,
                      child: const SizedBox(
                        width: 54,
                        height: 54,
                        child: Icon(Icons.add, color: Colors.white, size: 26),
                      ),
                    ),
                  ),
                ),
            ],
          ),
        );
      },
    );
  }

  Widget _buildSearchBar() {
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 12, 16, 4),
      child: Row(
        children: <Widget>[
          Expanded(
            child: TextField(
              controller: _searchController,
              textInputAction: TextInputAction.search,
              onSubmitted: (_) => _submitSearch(),
              style: const TextStyle(fontSize: 14, color: Color(0xFF1F2329)),
              decoration: InputDecoration(
                hintText: '搜索标题',
                hintStyle:
                    const TextStyle(fontSize: 14, color: Color(0xFF9AA0A6)),
                filled: true,
                fillColor: Colors.white,
                isDense: true,
                contentPadding: const EdgeInsets.symmetric(
                  horizontal: 12,
                  vertical: 11,
                ),
                prefixIcon: const Icon(
                  Icons.search,
                  size: 18,
                  color: Color(0xFF9AA0A6),
                ),
                suffixIcon: _searchController.text.isEmpty
                    ? null
                    : GestureDetector(
                        onTap: () => _searchController.clear(),
                        child: const Icon(
                          Icons.close,
                          size: 16,
                          color: Color(0xFF9AA0A6),
                        ),
                      ),
                border: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(10),
                  borderSide: const BorderSide(color: Color(0xFFE5E7EB)),
                ),
                enabledBorder: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(10),
                  borderSide: const BorderSide(color: Color(0xFFE5E7EB)),
                ),
                focusedBorder: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(10),
                  borderSide: const BorderSide(color: Color(0xFF2F6BFF)),
                ),
              ),
            ),
          ),
          const SizedBox(width: 8),
          SizedBox(
            width: 72,
            height: 42,
            child: FilledButton(
              onPressed: _controller.loading ? null : _submitSearch,
              style: FilledButton.styleFrom(
                minimumSize: const Size(0, 42),
                padding: EdgeInsets.zero,
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(10),
                ),
              ),
              child: const Text(
                '搜索',
                style: TextStyle(fontSize: 14, fontWeight: FontWeight.w600),
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildList() {
    if (_controller.loading && _controller.items.isEmpty) {
      return const StateView.loading(message: '加载中…');
    }
    final String? error = _controller.error;
    if (_controller.items.isEmpty) {
      if (error != null) {
        return StateView(
          type: AppStateType.error,
          title: '获取失败',
          message: error,
          actionLabel: '重试',
          onAction: _controller.refresh,
        );
      }
      return const StateView(message: '暂无内容');
    }

    return RefreshIndicator(
      onRefresh: _controller.refresh,
      child: ListView.builder(
        controller: _scrollController,
        padding: const EdgeInsets.fromLTRB(16, 8, 16, 100),
        keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
        itemCount: _controller.items.length + 1,
        itemBuilder: (BuildContext context, int index) {
          if (index == _controller.items.length) return _buildFooter();
          final BlogListItem item = _controller.items[index];
          return Padding(
            padding: const EdgeInsets.only(bottom: 10),
            child: BlogListCard(
              item: item,
              isType: widget.kind.isType,
              onTap: () => _openItem(item),
              onDelete:
                  _token == null ? null : () => _confirmDelete(item),
            ),
          );
        },
      ),
    );
  }

  Widget _buildFooter() {
    if (_controller.loadingMore) {
      return const Padding(
        padding: EdgeInsets.symmetric(vertical: 18),
        child: Center(
          child: SizedBox(
            width: 20,
            height: 20,
            child: CircularProgressIndicator(strokeWidth: 2),
          ),
        ),
      );
    }
    if (_controller.hasMore) {
      return Padding(
        padding: const EdgeInsets.symmetric(vertical: 8),
        child: Center(
          child: TextButton(
            onPressed: _loadMore,
            child: const Text('加载更多', style: TextStyle(fontSize: 13)),
          ),
        ),
      );
    }
    return const Padding(
      padding: EdgeInsets.symmetric(vertical: 18),
      child: Center(
        child: Text(
          '没有更多了',
          style: TextStyle(fontSize: 12, color: Color(0xFFB0B0B8)),
        ),
      ),
    );
  }

  Future<void> _openItem(BlogListItem item) async {
    if (widget.kind.isType) {
      final bool? saved = await _route.push<bool>(
        AppRoutes.blogTypeEdit(widget.kind.typeNo, id: item.id),
      );
      if (!mounted || saved != true) return;
      _controller.refresh();
      return;
    }
    await _route.push<bool>(
      AppRoutes.blogDetail(widget.kind.typeNo, item.id),
    );
    if (!mounted) return;
    _controller.refresh();
  }

  Future<void> _openCreate() async {
    final bool? saved = await _route.push<bool>(_createLocation());
    if (!mounted || saved != true) return;
    _controller.refresh();
  }

  String _createLocation() {
    switch (widget.kind) {
      case BlogModuleKind.article:
        return AppRoutes.blogEdit();
      case BlogModuleKind.fastNote:
      case BlogModuleKind.diary:
        return AppRoutes.blogNoteEdit(widget.kind.typeNo);
      case BlogModuleKind.noteType:
      case BlogModuleKind.techType:
      case BlogModuleKind.tagType:
      case BlogModuleKind.fastNoteType:
        return AppRoutes.blogTypeEdit(widget.kind.typeNo);
    }
  }

  Future<void> _confirmDelete(BlogListItem item) async {
    final bool? confirmed = await showDialog<bool>(
      context: context,
      builder: (BuildContext dialogContext) {
        return AlertDialog(
          title: Text('删除${widget.kind.label}'),
          content: Text('确定删除「${item.title}」？删除后不可恢复。'),
          actions: <Widget>[
            TextButton(
              onPressed: () => Navigator.of(dialogContext).pop(false),
              child: const Text('取消'),
            ),
            TextButton(
              onPressed: () => Navigator.of(dialogContext).pop(true),
              child: const Text(
                '删除',
                style: TextStyle(color: Color(0xFFE5484D)),
              ),
            ),
          ],
        );
      },
    );
    if (confirmed != true || !mounted) return;
    final String message = await _controller.remove(item);
    if (!mounted) return;
    _toast(message);
  }
}
