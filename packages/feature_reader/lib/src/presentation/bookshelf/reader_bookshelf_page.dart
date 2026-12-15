import 'package:app_core/app_core.dart';
import 'package:app_ui/app_ui.dart';
import 'package:business_api/business_api.dart';
import 'package:cupertino_ui/cupertino_ui.dart';
import 'package:material_ui/material_ui.dart';

import '../../data/models/reader_book.dart';
import '../../domain/reader_repository.dart';
import 'reader_bookshelf_controller.dart';

/// 书架：封面网格、阅读进度、批量本地移除与下拉刷新。
class ReaderBookshelfPage extends StatefulWidget {
  const ReaderBookshelfPage({
    super.key,
    this.onRequestSearch,
    this.refreshSignal,
  });

  /// 书架空态「去搜索」的落点：切换到阅读应用的搜索 tab。
  final VoidCallback? onRequestSearch;

  /// 外部刷新信号：切回书架 tab、或搜索页加入书架后触发静默刷新。
  final Listenable? refreshSignal;

  @override
  State<ReaderBookshelfPage> createState() => _ReaderBookshelfPageState();
}

class _ReaderBookshelfPageState extends State<ReaderBookshelfPage> {
  late final RouteService _routes;
  late final ReaderBookshelfController _controller;

  @override
  void initState() {
    super.initState();
    final ServiceLocator locator = ServiceLocator.instance;
    _routes = locator.locate<RouteService>();
    _controller = ReaderBookshelfController(
      repository: locator.locate<ReaderRepository>(),
      auth: locator.locate<AuthService>(),
    )..load();
    widget.refreshSignal?.addListener(_onRefreshSignal);
  }

  @override
  void dispose() {
    widget.refreshSignal?.removeListener(_onRefreshSignal);
    _controller.dispose();
    super.dispose();
  }

  void _onRefreshSignal() {
    if (mounted) _controller.refresh();
  }

  Future<void> _openBook(ReaderShelfBook book) async {
    if (_controller.editing) {
      _controller.toggleSelected(book.bookId);
      return;
    }
    await _routes.push(AppRoutes.readerBook(book.bookId));
    if (mounted) {
      await _controller.refresh();
    }
  }

  Future<void> _openLogin() async {
    await _routes.push(AppRoutes.login);
    if (mounted) {
      await _controller.load();
    }
  }

  /// 搜索是阅读应用的独立 tab，这里只做切换，不再压栈。
  void _openSearch() => widget.onRequestSearch?.call();

  Future<void> _confirmDelete() async {
    final int count = _controller.selected.length;
    final bool? confirmed = await showCupertinoDialog<bool>(
      context: context,
      builder: (BuildContext context) => CupertinoAlertDialog(
        title: const Text('从书架移除'),
        content: Text('移除后不会影响阅读记录，重新搜索可再次加入。已选 $count 本。'),
        actions: <Widget>[
          CupertinoDialogAction(
            onPressed: () => Navigator.of(context).pop(false),
            child: const Text('取消'),
          ),
          CupertinoDialogAction(
            isDestructiveAction: true,
            onPressed: () => Navigator.of(context).pop(true),
            child: const Text('移除'),
          ),
        ],
      ),
    );
    if (confirmed == true) {
      await _controller.deleteSelected();
    }
  }

  void _maybeShowWarning() {
    final String? warning = _controller.warning;
    if (warning == null) return;
    _controller.consumeWarning();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(warning), behavior: SnackBarBehavior.floating),
      );
    });
  }

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: _controller,
      builder: (BuildContext context, _) {
        _maybeShowWarning();
        return AppPage(
          title: '书架',
          actions: <Widget>[
            if (_controller.books.isNotEmpty)
              TextButton(
                onPressed: _controller.toggleEditing,
                child: Text(_controller.editing ? '完成' : '编辑'),
              ),
          ],
          child: Column(
            children: <Widget>[
              Expanded(child: _buildBody()),
              if (_controller.editing) _buildEditBar(),
            ],
          ),
        );
      },
    );
  }

  Widget _buildBody() {
    if (!_controller.isLoggedIn) {
      return StateView(
        title: '登录后查看书架',
        message: '阅读进度会跟随账号同步到服务器。',
        actionLabel: '去登录',
        onAction: _openLogin,
      );
    }

    if (_controller.books.isEmpty) {
      switch (_controller.status) {
        case ReaderShelfStatus.initial:
        case ReaderShelfStatus.loading:
          return const StateView.loading(message: '正在加载书架…');
        case ReaderShelfStatus.error:
          return _buildRefreshableState(
            StateView(
              type: AppStateType.error,
              message: _controller.error,
              actionLabel: '重试',
              onAction: _controller.refresh,
            ),
          );
        case ReaderShelfStatus.ready:
          return _buildRefreshableState(
            StateView(
              title: '书架空空如也',
              message: '可以下拉刷新，或搜索一本小说开始阅读。',
              actionLabel: '去搜索',
              onAction: _openSearch,
            ),
          );
      }
    }

    return RefreshIndicator(
      onRefresh: _controller.refresh,
      child: GridView.builder(
        physics: const AlwaysScrollableScrollPhysics(),
        padding: const EdgeInsets.fromLTRB(16, 12, 16, 32),
        gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
          crossAxisCount: 3,
          mainAxisSpacing: 18,
          crossAxisSpacing: 12,
          childAspectRatio: 0.52,
        ),
        itemCount: _controller.books.length,
        itemBuilder: (BuildContext context, int index) {
          final ReaderShelfBook book = _controller.books[index];
          return _ReaderBookTile(
            book: book,
            editing: _controller.editing,
            selected: _controller.isSelected(book.bookId),
            onTap: () => _openBook(book),
          );
        },
      ),
    );
  }

  Widget _buildRefreshableState(Widget child) {
    return RefreshIndicator(
      onRefresh: _controller.refresh,
      child: CustomScrollView(
        physics: const AlwaysScrollableScrollPhysics(),
        slivers: <Widget>[
          SliverFillRemaining(hasScrollBody: false, child: child),
        ],
      ),
    );
  }

  Widget _buildEditBar() {
    return Container(
      padding: const EdgeInsets.fromLTRB(16, 10, 16, 10),
      decoration: const BoxDecoration(
        color: Color(0xFFFFFFFF),
        border: Border(top: BorderSide(color: Color(0x14000000), width: 0.5)),
      ),
      child: Row(
        children: <Widget>[
          Expanded(
            child: Text(
              '已选 ${_controller.selected.length} 本',
              style: const TextStyle(
                fontSize: 14,
                fontWeight: FontWeight.w600,
                color: Color(0xFF3A3A40),
              ),
            ),
          ),
          TextButton(
            onPressed: _controller.hasSelection ? _confirmDelete : null,
            child: const Text('从书架移除'),
          ),
        ],
      ),
    );
  }
}

class _ReaderBookTile extends StatelessWidget {
  const _ReaderBookTile({
    required this.book,
    required this.editing,
    required this.selected,
    required this.onTap,
  });

  final ReaderShelfBook book;
  final bool editing;
  final bool selected;
  final VoidCallback onTap;

  static const List<Color> _coverColors = <Color>[
    Color(0xFF5B7DB1),
    Color(0xFF8A6D9E),
    Color(0xFF5E9E8A),
    Color(0xFFB0796A),
    Color(0xFF7A8FB5),
    Color(0xFF9E8A5E),
  ];

  @override
  Widget build(BuildContext context) {
    final String progress =
        book.lastReadChapterName != null && book.lastReadChapterName!.isNotEmpty
        ? '读到 ${book.lastReadChapterName}'
        : (book.lastReadChapterIndex != null
              ? '读到第 ${book.lastReadChapterIndex! + 1} 章'
              : ((book.lastReadChapterUrl ?? '').isNotEmpty ? '继续阅读' : '未开始'));

    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTap: onTap,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Expanded(
            child: ClipRRect(
              borderRadius: BorderRadius.circular(10),
              child: Stack(
                fit: StackFit.expand,
                children: <Widget>[
                  Image.network(
                    book.coverUrl,
                    fit: BoxFit.cover,
                    errorBuilder: (_, _, _) => _CoverFallback(book: book),
                    loadingBuilder: (
                      BuildContext context,
                      Widget child,
                      ImageChunkEvent? progress,
                    ) => progress == null ? child : _CoverFallback(book: book),
                  ),
                  if (editing)
                    Container(
                      color: selected
                          ? Colors.black.withValues(alpha: 0.28)
                          : Colors.transparent,
                      alignment: Alignment.topRight,
                      padding: const EdgeInsets.all(6),
                      child: Container(
                        width: 22,
                        height: 22,
                        decoration: BoxDecoration(
                          color: selected
                              ? const Color(0xFF2F6BFF)
                              : Colors.white.withValues(alpha: 0.9),
                          shape: BoxShape.circle,
                          border: Border.all(
                            color: selected
                                ? Colors.white
                                : const Color(0xFFC8C8CE),
                            width: 1.5,
                          ),
                        ),
                        child: selected
                            ? const Icon(
                                Icons.check,
                                size: 15,
                                color: Colors.white,
                              )
                            : null,
                      ),
                    ),
                ],
              ),
            ),
          ),
          const SizedBox(height: 6),
          Text(
            book.bookName,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: const TextStyle(
              fontSize: 13,
              fontWeight: FontWeight.w600,
              color: Color(0xFF111114),
            ),
          ),
          const SizedBox(height: 2),
          Text(
            progress,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: const TextStyle(fontSize: 11, color: Color(0xFF8A8A91)),
          ),
        ],
      ),
    );
  }
}

class _CoverFallback extends StatelessWidget {
  const _CoverFallback({required this.book});

  final ReaderShelfBook book;

  @override
  Widget build(BuildContext context) {
    final Color color =
        _ReaderBookTile._coverColors[(book.bookId.hashCode & 0x7fffffff) %
            _ReaderBookTile._coverColors.length];
    final String initial = book.bookName.isEmpty
        ? '书'
        : book.bookName.substring(0, 1);
    return Container(
      color: color,
      alignment: Alignment.center,
      child: Text(
        initial,
        style: TextStyle(
          fontSize: 26,
          fontWeight: FontWeight.w700,
          color: Colors.white.withValues(alpha: 0.92),
        ),
      ),
    );
  }
}
