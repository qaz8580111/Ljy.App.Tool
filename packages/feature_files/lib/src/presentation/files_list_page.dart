import 'dart:async';
import 'dart:convert';

import 'package:app_core/app_core.dart';
import 'package:app_ui/app_ui.dart';
import 'package:business_api/business_api.dart';
import 'package:file_selector/file_selector.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import '../data/files_api.dart' show FilesApi, FilesApiException;
import '../domain/sys_file.dart';

class FilesListPage extends StatefulWidget {
  const FilesListPage({super.key, required this.api});

  final FilesApi api;

  @override
  State<FilesListPage> createState() => _FilesListPageState();
}

enum _FileAction { download, delete }

enum _Operation { choosing, uploading, downloading, confirmingDelete, deleting }

class _FilesListPageState extends State<FilesListPage> {
  static const int _mib = 1024 * 1024;
  static final RegExp _invalidName = RegExp(
    r'[<>:"/\\|?*\x00-\x1f\x7f-\x9f\u202a-\u202e\u2066-\u2069]',
  );
  static final RegExp _reservedName = RegExp(
    r'^(CON|PRN|AUX|NUL|COM[1-9¹²³]|LPT[1-9¹²³])(?:\s*\.|$)',
    caseSensitive: false,
  );

  final ScrollController _scroll = ScrollController();
  List<SysFileItem> _rows = <SysFileItem>[];
  int _generation = 0;
  int _nextPage = 1;
  bool _hasMore = false;
  bool _refreshing = false;
  bool _loadingMore = false;
  bool _firstPageFailed = false;
  bool _nextPageFailed = false;
  bool _manualNextPage = false;
  _Operation? _operation;
  double? _progress;
  String? _notice;

  @override
  void initState() {
    super.initState();
    _scroll.addListener(_maybeLoadMore);
    unawaited(_refresh());
  }

  @override
  void dispose() {
    _scroll.dispose();
    super.dispose();
  }

  void _checkAfterLayout() {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) _maybeLoadMore();
    });
  }

  void _maybeLoadMore() {
    if (_nextPageFailed || _manualNextPage || !_scroll.hasClients) return;
    if (_scroll.position.extentAfter < 200) unawaited(_loadMore());
  }

  Future<void> _refreshFromGesture() async {
    if (_operation == null && !_refreshing) await _refresh();
  }

  Future<void> _refresh() async {
    // A previous next-page response must not write into a refreshed list.
    final int generation = ++_generation;
    setState(() {
      _refreshing = true;
      _loadingMore = false;
      _firstPageFailed = false;
      _nextPageFailed = false;
      _manualNextPage = false;
      _hasMore = false;
      _nextPage = 1;
    });
    try {
      final SysFilePage page = await widget.api.list(pageIndex: 1);
      if (!mounted || generation != _generation) return;
      setState(() {
        _rows = <SysFileItem>[];
        _acceptPage(page);
      });
      if (_scroll.hasClients) _scroll.jumpTo(0);
    } on Object {
      if (!mounted || generation != _generation) return;
      setState(() => _firstPageFailed = true);
    } finally {
      if (mounted && generation == _generation) {
        setState(() => _refreshing = false);
        _checkAfterLayout();
      }
    }
  }

  Future<void> _loadMore() async {
    if (_operation != null || _refreshing || _loadingMore || !_hasMore) return;
    final int generation = _generation;
    setState(() {
      _loadingMore = true;
      _nextPageFailed = false;
    });
    try {
      final SysFilePage page = await widget.api.list(pageIndex: _nextPage);
      if (!mounted || generation != _generation) return;
      setState(() => _acceptPage(page));
    } on Object {
      if (!mounted || generation != _generation) return;
      setState(() => _nextPageFailed = true);
    } finally {
      if (mounted && generation == _generation) {
        setState(() => _loadingMore = false);
        _checkAfterLayout();
      }
    }
  }

  void _acceptPage(SysFilePage page) {
    final Set<String> seen = _rows.map((item) => item.id).toSet();
    final int previousLength = _rows.length;
    _rows.addAll(page.rows.where((item) => seen.add(item.id)));
    _hasMore = page.hasMore;
    // Don't spin on a server page that makes no progress.
    _manualNextPage = _rows.length == previousLength;
    _nextPage++;
  }

  bool _startOperation(_Operation operation) {
    if (_operation != null) return false;
    setState(() {
      _operation = operation;
      _progress = null;
    });
    return true;
  }

  void _finishOperation() {
    if (!mounted) return;
    setState(() {
      _operation = null;
      _progress = null;
    });
    _checkAfterLayout();
  }

  void _reportProgress(_Operation operation, int received, int? total) {
    if (!mounted || _operation != operation) return;
    final double? progress = total == null || total <= 0
        ? null
        : (received / total).clamp(0.0, 1.0).toDouble();
    if (_progress != progress) setState(() => _progress = progress);
  }

  Future<void> _upload() async {
    if (!_startOperation(_Operation.choosing)) return;
    try {
      final XFile? file;
      if (!kIsWeb && defaultTargetPlatform == TargetPlatform.iOS) {
        final path = await const MethodChannel('com.ljy.app/host')
            .invokeMethod<String>('openFile');
        file = path == null ? null : XFile(path);
      } else {
        file = await openFile();
      }
      if (!mounted || file == null) return;
      final String name = file.name;
      if (name.trim() != name ||
          name.isEmpty ||
          name.startsWith('.') ||
          name.endsWith('.') ||
          utf8.encode(name).length > 255 ||
          _reservedName.hasMatch(name) ||
          _invalidName.hasMatch(name)) {
        setState(() => _notice = '文件名无效，请重命名后重试。');
        return;
      }
      final int size = await file.length();
      if (!mounted) return;
      if (size <= 0 || size > 30 * _mib) {
        setState(() => _notice = '请选择非空且不超过 30 MiB 的文件。');
        return;
      }
      setState(() {
        _operation = _Operation.uploading;
        _notice = null;
      });
      await widget.api.upload(
        file,
        onProgress: (count, total) =>
            _reportProgress(_Operation.uploading, count, total),
      );
      if (!mounted) return;
      setState(() => _notice = '上传成功');
      await _refresh();
    } on FilesApiException catch (error) {
      if (mounted) setState(() => _notice = error.message);
    } on Exception {
      if (mounted) {
        setState(
          () => _notice = _operation == _Operation.choosing
              ? '无法打开文件选择器或读取所选文件。'
              : '无法完成上传，请重试。',
        );
      }
    } finally {
      _finishOperation();
    }
  }

  Future<void> _download(SysFileItem item) async {
    if (!_startOperation(_Operation.downloading)) return;
    setState(() => _notice = null);
    try {
      await widget.api.download(
        item,
        onProgress: (count, total) =>
            _reportProgress(_Operation.downloading, count, total),
      );
    } on FilesApiException catch (error) {
      if (mounted) setState(() => _notice = error.message);
    } on Exception {
      if (mounted) setState(() => _notice = '下载失败，请重试。');
    } finally {
      _finishOperation();
    }
  }

  Future<void> _confirmDelete(SysFileItem item) async {
    if (!_startOperation(_Operation.confirmingDelete)) return;
    try {
      final bool? confirmed = await showDialog<bool>(
        context: context,
        builder: (BuildContext dialogContext) => AlertDialog(
          title: const Text('删除文件'),
          content: Text('确定删除「${item.fileName}」？删除后不可恢复。'),
          scrollable: true,
          actions: <Widget>[
            TextButton(
              onPressed: () => Navigator.of(dialogContext).pop(false),
              child: const Text('取消'),
            ),
            TextButton(
              onPressed: () => Navigator.of(dialogContext).pop(true),
              child: Text(
                '删除',
                style: TextStyle(
                  color: Theme.of(dialogContext).colorScheme.error,
                ),
              ),
            ),
          ],
        ),
      );
      if (!mounted || confirmed != true) return;
      setState(() {
        // Ignore any pending page response while the server list is changing.
        _generation++;
        _loadingMore = false;
        _refreshing = false;
        _operation = _Operation.deleting;
        _notice = null;
      });
      try {
        await widget.api.delete(item.id);
        if (!mounted) return;
        setState(() {
          _rows.removeWhere((row) => row.id == item.id);
          _notice = '已删除';
        });
      } on Object {
        if (!mounted) return;
        setState(() => _notice = '删除失败，正在尝试刷新列表。');
      }
      await _refresh();
    } finally {
      _finishOperation();
    }
  }

  void _openDetail(SysFileItem item) {
    final RouteService route = ServiceLocator.instance.locate<RouteService>();
    unawaited(route.push<void>(AppRoutes.fileDetailPath(item.id)));
  }

  @override
  Widget build(BuildContext context) {
    final bool unlocked = _operation == null;
    return AppPage(
      title: '文件',
      actions: <Widget>[
        IconButton(
          tooltip: '上传文件',
          onPressed: unlocked ? _upload : null,
          icon: const Icon(Icons.upload_file),
        ),
      ],
      child: Column(
        children: <Widget>[
          _buildOperation(),
          if (_notice case final String notice)
            Material(
              color: Theme.of(context).colorScheme.surface,
              child: ListTile(
                dense: true,
                title: Semantics(liveRegion: true, child: Text(notice)),
                trailing: IconButton(
                  tooltip: '关闭提示',
                  onPressed: () => setState(() => _notice = null),
                  icon: const Icon(Icons.close),
                ),
              ),
            ),
          Expanded(
            child: RefreshIndicator(
              onRefresh: _refreshFromGesture,
              child: CustomScrollView(
                controller: _scroll,
                physics: const AlwaysScrollableScrollPhysics(),
                slivers: _buildSlivers(),
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildOperation() {
    final String? label = switch (_operation) {
      _Operation.uploading => '上传中',
      _Operation.downloading => '下载中',
      _Operation.deleting => '删除中',
      _ => null,
    };
    if (label == null) return const SizedBox.shrink();
    final double? progress = _progress;
    final String text = progress == null
        ? '$label…'
        : '$label ${(progress * 100).floor()}%';
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 8, 16, 4),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: <Widget>[
          Text(text),
          const SizedBox(height: 6),
          LinearProgressIndicator(value: progress, semanticsLabel: label),
        ],
      ),
    );
  }

  List<Widget> _buildSlivers() {
    if (_rows.isEmpty && !_hasMore) {
      return <Widget>[
        SliverFillRemaining(
          hasScrollBody: false,
          child: _refreshing || _operation == _Operation.deleting
              ? const StateView.loading(message: '加载中…')
              : _firstPageFailed
              ? StateView(
                  type: AppStateType.error,
                  title: '获取文件失败',
                  actionLabel: '重试',
                  onAction: _operation == null ? _refreshFromGesture : null,
                )
              : const StateView(title: '暂无文件', message: '下拉刷新'),
        ),
      ];
    }

    return <Widget>[
      SliverPadding(
        padding: const EdgeInsets.fromLTRB(16, 8, 16, 0),
        sliver: SliverList(
          delegate: SliverChildBuilderDelegate(
            (_, index) => _buildRow(_rows[index]),
            childCount: _rows.length,
          ),
        ),
      ),
      SliverToBoxAdapter(child: _buildFooter()),
    ];
  }

  Widget _buildFooter() {
    if (_loadingMore || _refreshing) {
      return const Padding(
        padding: EdgeInsets.all(16),
        child: Center(child: CircularProgressIndicator(strokeWidth: 2)),
      );
    }
    if (_firstPageFailed || _nextPageFailed || _hasMore) {
      final String label = _firstPageFailed
          ? '刷新失败，点击重试'
          : _nextPageFailed
          ? '加载更多失败，点击重试'
          : '加载更多';
      return Center(
        child: TextButton(
          onPressed: _operation != null
              ? null
              : _firstPageFailed
              ? _refreshFromGesture
              : _loadMore,
          child: Text(label),
        ),
      );
    }
    if (_operation != null) return const SizedBox.shrink();
    return const Padding(
      padding: EdgeInsets.all(16),
      child: Center(child: Text('没有更多了')),
    );
  }

  Widget _buildRow(SysFileItem item) {
    final bool unlocked = _operation == null;
    return AppCard(
      key: ValueKey<String>(item.id),
      margin: const EdgeInsets.only(bottom: 10),
      padding: const EdgeInsets.only(left: 12, right: 4, top: 4, bottom: 4),
      onTap: unlocked ? () => _openDetail(item) : null,
      child: Row(
        children: <Widget>[
          Expanded(
            flex: 3,
            child: Text(
              item.fileName,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
            ),
          ),
          const SizedBox(width: 8),
          Text(
            _formatSize(item.fileSize),
            style: Theme.of(context).textTheme.bodySmall,
          ),
          const SizedBox(width: 8),
          Flexible(
            flex: 4,
            child: Text(
              item.createTime.isEmpty ? '—' : item.createTime,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: Theme.of(context).textTheme.bodySmall,
            ),
          ),
          PopupMenuButton<_FileAction>(
            enabled: unlocked,
            tooltip: '文件操作',
            icon: const Icon(Icons.more_vert),
            onSelected: (_FileAction action) {
              switch (action) {
                case _FileAction.download:
                  unawaited(_download(item));
                case _FileAction.delete:
                  unawaited(_confirmDelete(item));
              }
            },
            itemBuilder: (_) => const <PopupMenuEntry<_FileAction>>[
              PopupMenuItem<_FileAction>(
                value: _FileAction.download,
                child: Text('下载'),
              ),
              PopupMenuItem<_FileAction>(
                value: _FileAction.delete,
                child: Text('删除'),
              ),
            ],
          ),
        ],
      ),
    );
  }

  String _formatSize(int bytes) {
    if (bytes < 1024) return '$bytes B';
    if (bytes < _mib) return '${(bytes / 1024).toStringAsFixed(1)} KB';
    return '${(bytes / _mib).toStringAsFixed(1)} MB';
  }
}
