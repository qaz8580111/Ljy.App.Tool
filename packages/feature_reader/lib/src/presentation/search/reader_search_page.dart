import 'package:app_core/app_core.dart';
import 'package:app_ui/app_ui.dart';
import 'package:business_api/business_api.dart';
import 'package:material_ui/material_ui.dart';

import '../../data/models/reader_book.dart';
import '../../domain/reader_repository.dart';
import 'reader_search_controller.dart';

/// 搜索：关键词、历史记录与结果列表，点击结果直接进入阅读器。
class ReaderSearchPage extends StatefulWidget {
  const ReaderSearchPage({super.key, this.onAddedToShelf});

  /// 加入书架成功后切回书架 tab；为 null 时（独立路由打开）直接返回上一页。
  final VoidCallback? onAddedToShelf;

  @override
  State<ReaderSearchPage> createState() => _ReaderSearchPageState();
}

class _ReaderSearchPageState extends State<ReaderSearchPage> {
  late final RouteService _routes;
  late final ReaderSearchController _controller;
  final TextEditingController _input = TextEditingController();

  @override
  void initState() {
    super.initState();
    final ServiceLocator locator = ServiceLocator.instance;
    _routes = locator.locate<RouteService>();
    _controller = ReaderSearchController(
      repository: locator.locate<ReaderRepository>(),
      auth: locator.locate<AuthService>(),
    );
  }

  @override
  void dispose() {
    _controller.dispose();
    _input.dispose();
    super.dispose();
  }

  Future<void> _search(String value) async {
    _input.text = value;
    _input.selection = TextSelection.collapsed(offset: value.length);
    FocusScope.of(context).unfocus();
    await _controller.search(value);
  }

  Future<void> _openLogin() async {
    await _routes.push(AppRoutes.login);
    if (mounted) setState(() {});
  }

  Future<void> _addToShelf(ReaderSearchBook book) async {
    final bool? confirmed = await showDialog<bool>(
      context: context,
      builder: (BuildContext context) => AlertDialog(
        title: const Text('加入书架'),
        content: Text('将《${book.bookName}》加入书架？'),
        actions: <Widget>[
          TextButton(
            onPressed: () => Navigator.of(context).pop(false),
            child: const Text('取消'),
          ),
          TextButton(
            onPressed: () => Navigator.of(context).pop(true),
            child: const Text('加入'),
          ),
        ],
      ),
    );
    if (confirmed != true) return;

    final String? error = await _controller.addToShelf(book);
    if (!mounted) return;
    if (error != null) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(error), behavior: SnackBarBehavior.floating),
      );
      return;
    }
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(
        content: Text('已加入书架'),
        behavior: SnackBarBehavior.floating,
      ),
    );
    final VoidCallback? onAdded = widget.onAddedToShelf;
    if (onAdded != null) {
      onAdded();
    } else {
      Navigator.of(context).maybePop();
    }
  }

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: _controller,
      builder: (BuildContext context, _) {
        return AppPage(
          title: '搜索',
          child: Column(
            children: <Widget>[
              _buildSearchBar(),
              Expanded(child: _buildBody()),
            ],
          ),
        );
      },
    );
  }

  Widget _buildSearchBar() {
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 8, 16, 8),
      child: Row(
        children: <Widget>[
          Expanded(
            child: TextField(
              controller: _input,
              textInputAction: TextInputAction.search,
              onSubmitted: _search,
              decoration: InputDecoration(
                hintText: '输入书名或作者',
                prefixIcon: const Icon(Icons.search, size: 20),
                isDense: true,
                filled: true,
                fillColor: const Color(0xFFFFFFFF),
                contentPadding:
                    const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
                border: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(12),
                  borderSide: BorderSide.none,
                ),
              ),
            ),
          ),
          const SizedBox(width: 8),
          TextButton(
            onPressed: _controller.loading ? null : () => _search(_input.text),
            child: const Text('搜索'),
          ),
        ],
      ),
    );
  }

  Widget _buildBody() {
    if (!_controller.isLoggedIn) {
      return StateView(
        title: '登录后搜索',
        message: '登录后可以搜索书籍并添加到书架。',
        actionLabel: '去登录',
        onAction: _openLogin,
      );
    }

    if (_controller.loading) {
      return const StateView.loading(message: '正在搜索…');
    }

    if (_controller.error != null) {
      return StateView(
        type: AppStateType.error,
        message: _controller.error,
        actionLabel: '重试',
        onAction: () => _controller.search(_controller.keyword),
      );
    }

    if (!_controller.searched) {
      return _buildHistory();
    }

    if (_controller.results.isEmpty) {
      return StateView(
        message: '没有找到与「${_controller.keyword}」相关的书籍',
      );
    }

    return ListView.separated(
      padding: const EdgeInsets.fromLTRB(16, 4, 16, 24),
      itemCount: _controller.results.length,
      separatorBuilder: (_, _) => const SizedBox(height: 10),
      itemBuilder: (BuildContext context, int index) {
        final ReaderSearchBook book = _controller.results[index];
        return _SearchResultTile(book: book, onAdd: () => _addToShelf(book));
      },
    );
  }

  Widget _buildHistory() {
    if (!_controller.hasHistory) {
      return const StateView(message: '输入书名或作者开始搜索');
    }
    return ListView(
      padding: const EdgeInsets.fromLTRB(16, 8, 16, 24),
      children: <Widget>[
        Row(
          children: <Widget>[
            const Expanded(
              child: Text(
                '搜索历史',
                style: TextStyle(
                  fontSize: 14,
                  fontWeight: FontWeight.w600,
                  color: Color(0xFF3A3A40),
                ),
              ),
            ),
            TextButton(
              onPressed: _controller.clearHistory,
              child: const Text('清空'),
            ),
          ],
        ),
        Wrap(
          spacing: 8,
          runSpacing: 8,
          children: _controller.history
              .map(
                (String keyword) => ActionChip(
                  label: Text(keyword),
                  onPressed: () => _search(keyword),
                ),
              )
              .toList(growable: false),
        ),
      ],
    );
  }
}

class _SearchResultTile extends StatelessWidget {
  const _SearchResultTile({required this.book, required this.onAdd});

  final ReaderSearchBook book;
  final VoidCallback onAdd;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: const Color(0xFFFFFFFF),
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: const Color(0x0F000000)),
      ),
      child: Row(
        children: <Widget>[
          ClipRRect(
            borderRadius: BorderRadius.circular(8),
            child: SizedBox(
              width: 52,
              height: 72,
              child: Image.network(
                book.displayCoverUrl,
                fit: BoxFit.cover,
                errorBuilder: (_, _, _) => _coverFallback(),
              ),
            ),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[
                Text(
                  book.bookName,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    fontSize: 15,
                    fontWeight: FontWeight.w600,
                    color: Color(0xFF111114),
                  ),
                ),
                const SizedBox(height: 4),
                Text(
                  book.author.isEmpty ? '佚名' : book.author,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    fontSize: 12,
                    color: Color(0xFF8A8A91),
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(width: 8),
          TextButton(onPressed: onAdd, child: const Text('加入')),
        ],
      ),
    );
  }

  Widget _coverFallback() {
    return Container(
      color: const Color(0xFF5B7DB1),
      alignment: Alignment.center,
      child: Text(
        book.bookName.isEmpty ? '书' : book.bookName.substring(0, 1),
        style: const TextStyle(
          fontSize: 20,
          fontWeight: FontWeight.w700,
          color: Colors.white,
        ),
      ),
    );
  }
}
