import 'dart:async';

import 'package:app_core/app_core.dart';
import 'package:app_ui/app_ui.dart';
import 'package:business_api/business_api.dart';
import 'package:material_ui/material_ui.dart';

import '../../data/models/reader_chapter.dart';
import '../../data/models/reader_config.dart';
import '../../domain/reader_repository.dart';
import 'reader_chapter_drawer.dart';
import 'reader_controller.dart';
import 'reader_paged_view.dart';
import 'reader_palette.dart';
import 'reader_scroll_view.dart';
import 'reader_settings_sheet.dart';

/// 沉浸式阅读页：浮动菜单 + 目录抽屉 + 设置弹层。
///
/// 该页面不使用 AppPage，因为阅读时需要隐藏系统导航栏、独占整屏。
class ReaderPage extends StatefulWidget {
  const ReaderPage({super.key, required this.bookId, this.initialChapterIndex});

  final String bookId;
  final int? initialChapterIndex;

  @override
  State<ReaderPage> createState() => _ReaderPageState();
}

class _ReaderPageState extends State<ReaderPage> {
  late final RouteService _routes;
  late final ReaderController _controller;
  final GlobalKey<ScaffoldState> _scaffoldKey = GlobalKey<ScaffoldState>();

  bool _menuVisible = false;
  ReaderPageTurner? _turner;
  int _drawerOpenToken = 0;
  ReaderChapter? _chapterToOpenAtEnd;
  bool _switchingChapter = false;

  ReaderChapter? _restoredChapter;
  int _restoredPageIndex = 0;
  double _restoredOffset = 0;
  double _latestScrollOffset = 0;

  @override
  void initState() {
    super.initState();
    final ServiceLocator locator = ServiceLocator.instance;
    _routes = locator.locate<RouteService>();
    final ReaderRepository repository = locator.locate<ReaderRepository>();
    _controller = ReaderController(
      repository: repository,
      auth: locator.locate<AuthService>(),
      bookId: widget.bookId,
      initialChapterIndex: widget.initialChapterIndex,
    );
    unawaited(_controller.initialize());
  }

  @override
  void dispose() {
    unawaited(
      _controller.saveReadingProgress(
        // 滚动模式的页码由页内偏移决定，不能沿用进入本章时的页码。
        pageIndex: _controller.config.pageMode == ReaderPageMode.slide
            ? _restoredPageIndex
            : null,
        scrollOffset: _latestScrollOffset,
      ),
    );
    _controller.dispose();
    super.dispose();
  }

  int _restorePageFor(ReaderChapter chapter) {
    if (!identical(_restoredChapter, chapter)) {
      _restoredChapter = chapter;
      final ReaderRestorePoint? point = _controller.restorePointFor(chapter);
      _restoredPageIndex = point?.pageIndex ?? 0;
      _restoredOffset = point?.scrollOffset ?? 0;
      _latestScrollOffset = _restoredOffset;
      if (point != null) {
        WidgetsBinding.instance.addPostFrameCallback((_) {
          if (mounted && identical(_controller.currentChapter, chapter)) {
            _controller.clearRestore();
          }
        });
      }
    }
    return _restoredPageIndex;
  }

  void _toggleMenu() {
    setState(() => _menuVisible = !_menuVisible);
  }

  void _hideMenu() {
    if (_menuVisible) setState(() => _menuVisible = false);
  }

  Future<void> _openLogin() async {
    await _routes.push(AppRoutes.login);
    if (mounted) await _controller.retry();
  }

  Future<void> _selectChapter(int index) async {
    Navigator.of(context).pop();
    if (_switchingChapter || _controller.contentLoading) return;
    _chapterToOpenAtEnd = null;
    final bool ok = await _controller.goToPosition(index);
    if (!mounted) return;
    if (!ok) {
      final String message = _controller.contentError ?? '章节加载失败';
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(message), behavior: SnackBarBehavior.floating),
      );
    }
  }

  Future<bool> _nextChapter() => _switchChapter(previous: false);

  Future<bool> _previousChapter() => _switchChapter(previous: true);

  Future<bool> _switchChapter({
    required bool previous,
    bool openAtEnd = false,
  }) async {
    if (_switchingChapter || _controller.contentLoading) return false;
    final bool canSwitch = previous
        ? _controller.hasPreviousChapter
        : _controller.hasNextChapter;
    if (!canSwitch) {
      _showChapterMessage(previous ? '已经是第一章' : '已经是最后一章');
      return false;
    }

    _switchingChapter = true;
    _chapterToOpenAtEnd = openAtEnd
        ? _controller.chapters[_controller.currentPosition - 1]
        : null;
    try {
      final bool ok = await (previous
          ? _controller.previousChapter()
          : _controller.nextChapter());
      if (!ok) {
        _chapterToOpenAtEnd = null;
        if (mounted && _controller.status == ReaderStatus.ready) {
          _showChapterMessage(_controller.contentError ?? '章节加载失败');
        }
      }
      return ok;
    } finally {
      _switchingChapter = false;
    }
  }

  void _showChapterMessage(String message) {
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(
        SnackBar(content: Text(message), behavior: SnackBarBehavior.floating),
      );
  }

  void _handleTap(TapUpDetails details, double width) {
    if (_menuVisible) {
      _hideMenu();
      return;
    }
    if (_controller.config.pageMode == ReaderPageMode.scroll) {
      _toggleMenu();
      return;
    }
    final double dx = details.localPosition.dx;
    if (dx < width * 0.3) {
      _turner?.previousPage();
    } else if (dx > width * 0.7) {
      _turner?.nextPage();
    } else {
      _toggleMenu();
    }
  }

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: _controller,
      builder: (BuildContext context, _) {
        if (_controller.status == ReaderStatus.unauthorized) {
          return AppPage(
            title: _controller.bookName,
            child: StateView(
              title: '登录后继续阅读',
              message: '阅读进度会跟随账号同步到服务器。',
              actionLabel: '去登录',
              onAction: _openLogin,
            ),
          );
        }

        if (_controller.status == ReaderStatus.loading ||
            _controller.status == ReaderStatus.initial) {
          return AppPage(
            title: _controller.bookName,
            child: const StateView.loading(message: '正在加载目录…'),
          );
        }

        if (_controller.status == ReaderStatus.error) {
          return AppPage(
            title: _controller.bookName,
            child: StateView(
              type: AppStateType.error,
              message: _controller.error,
              actionLabel: '重试',
              onAction: _controller.retry,
            ),
          );
        }

        return _buildReader();
      },
    );
  }

  Widget _buildReader() {
    final ReaderConfig config = _controller.config;
    final ReaderPalette palette = ReaderPalette.of(config.theme);
    final ReaderChapter? chapter = _controller.currentChapter;

    return Scaffold(
      key: _scaffoldKey,
      backgroundColor: palette.background,
      drawerScrimColor: Colors.black38,
      drawerEnableOpenDragGesture: config.pageMode != ReaderPageMode.slide,
      drawer: ReaderChapterDrawer(
        chapters: _controller.chapters,
        currentIndex: _controller.currentPosition,
        palette: palette,
        openToken: _drawerOpenToken,
        onSelect: _selectChapter,
        onClose: () => Navigator.of(context).pop(),
      ),
      body: SafeArea(
        child: LayoutBuilder(
          builder: (BuildContext context, BoxConstraints constraints) {
            return Stack(
              children: <Widget>[
                Positioned.fill(
                  child: IgnorePointer(
                    ignoring: _controller.contentLoading,
                    child: GestureDetector(
                      behavior: HitTestBehavior.translucent,
                      onTapUp: (TapUpDetails details) =>
                          _handleTap(details, constraints.maxWidth),
                      child: _buildContent(palette, chapter),
                    ),
                  ),
                ),
                if (_controller.contentLoading)
                  const Positioned(
                    top: 0,
                    left: 0,
                    right: 0,
                    child: LinearProgressIndicator(minHeight: 2),
                  ),
                _buildMenu(palette),
              ],
            );
          },
        ),
      ),
    );
  }

  Widget _buildContent(ReaderPalette palette, ReaderChapter? chapter) {
    final ReaderChapterContent? content = _controller.content;
    if (chapter == null) {
      return const SizedBox.shrink();
    }
    if (content == null) {
      if (_controller.contentError != null) {
        return StateView(
          type: AppStateType.error,
          message: _controller.contentError,
          actionLabel: '重试',
          onAction: _controller.retry,
        );
      }
      return const StateView.loading(message: '正在加载章节…');
    }

    if (_controller.config.pageMode == ReaderPageMode.scroll) {
      return ReaderScrollView(
        content: content,
        config: _controller.config,
        palette: palette,
        chapterLabel: chapter.chapterName,
        restoreOffset: _restoreOffsetFor(chapter),
        onNextChapter: _nextChapter,
        onPreviousChapter: _previousChapter,
        onOffsetChanged: (double offset) {
          _latestScrollOffset = offset;
          // 同步到会话恢复点：切换阅读方式再切回来时仍停在当前位置。
          _restoredOffset = offset;
          unawaited(_controller.saveReadingProgress(scrollOffset: offset));
        },
      );
    }

    return ReaderPagedView(
      key: ObjectKey(chapter),
      content: content,
      config: _controller.config,
      palette: palette,
      chapterLabel: chapter.chapterName,
      restorePageIndex: _restorePageFor(chapter),
      openAtLastPage: identical(_chapterToOpenAtEnd, chapter),
      onPageChanged: (int page) {
        if (!identical(_controller.currentChapter, chapter)) return;
        if (identical(_chapterToOpenAtEnd, chapter)) {
          _chapterToOpenAtEnd = null;
        }
        _restoredPageIndex = page;
        unawaited(_controller.saveReadingProgress(pageIndex: page));
      },
      onNextChapter: _nextChapter,
      onPreviousChapter: () => _switchChapter(previous: true, openAtEnd: true),
      onBindTurner: (ReaderPageTurner turner) => _turner = turner,
    );
  }

  double _restoreOffsetFor(ReaderChapter chapter) {
    if (!identical(_restoredChapter, chapter)) {
      _restoredChapter = chapter;
      final ReaderRestorePoint? point = _controller.restorePointFor(chapter);
      _restoredPageIndex = point?.pageIndex ?? 0;
      _restoredOffset = point?.scrollOffset ?? 0;
      _latestScrollOffset = _restoredOffset;
      if (point != null) {
        WidgetsBinding.instance.addPostFrameCallback((_) {
          if (mounted && identical(_controller.currentChapter, chapter)) {
            _controller.clearRestore();
          }
        });
      }
    }
    return _restoredOffset;
  }

  Widget _buildMenu(ReaderPalette palette) {
    return Positioned(
      top: 0,
      left: 0,
      right: 0,
      bottom: 0,
      child: IgnorePointer(
        ignoring: !_menuVisible,
        child: AnimatedOpacity(
          duration: const Duration(milliseconds: 160),
          opacity: _menuVisible ? 1 : 0,
          child: Column(
            children: <Widget>[
              Container(
                color: palette.menuBackground,
                padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 8),
                child: SizedBox(
                  height: 44,
                  child: Stack(
                    alignment: Alignment.center,
                    children: <Widget>[
                      Align(
                        alignment: Alignment.centerLeft,
                        child: GestureDetector(
                          behavior: HitTestBehavior.opaque,
                          onTap: () => _routes.pop(),
                          child: Padding(
                            padding: const EdgeInsets.symmetric(horizontal: 10),
                            child: Row(
                              mainAxisSize: MainAxisSize.min,
                              children: <Widget>[
                                Icon(
                                  Icons.arrow_back_ios_new,
                                  size: 16,
                                  color: palette.foreground,
                                ),
                                const SizedBox(width: 2),
                                Text(
                                  '书架',
                                  style: TextStyle(
                                    fontSize: 13,
                                    color: palette.foreground,
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ),
                      ),
                      Padding(
                        // 左右留出返回区域宽度，长书名不会压到返回控件。
                        padding: const EdgeInsets.symmetric(horizontal: 72),
                        child: Text(
                          _controller.bookName,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                            fontSize: 15,
                            fontWeight: FontWeight.w600,
                            color: palette.foreground,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
              const Spacer(),
              Container(
                color: palette.menuBackground,
                padding: const EdgeInsets.symmetric(
                  horizontal: 12,
                  vertical: 8,
                ),
                child: Row(
                  children: <Widget>[
                    Expanded(
                      child: _MenuAction(
                        icon: Icons.list,
                        label: '目录',
                        palette: palette,
                        onTap: () {
                          _hideMenu();
                          setState(() => _drawerOpenToken++);
                          _scaffoldKey.currentState?.openDrawer();
                        },
                      ),
                    ),
                    Expanded(
                      child: _MenuAction(
                        icon: Icons.text_fields,
                        label: '设置',
                        palette: palette,
                        onTap: () => ReaderSettingsSheet.show(
                          context,
                          config: _controller.config,
                          palette: palette,
                          onChanged: _controller.updateConfig,
                        ),
                      ),
                    ),
                    Expanded(
                      child: _MenuAction(
                        icon: Icons.arrow_back_ios_new,
                        label: '上一章',
                        palette: palette,
                        enabled: _controller.hasPreviousChapter,
                        onTap: _previousChapter,
                      ),
                    ),
                    Expanded(
                      child: _MenuAction(
                        icon: Icons.arrow_forward_ios,
                        label: '下一章',
                        palette: palette,
                        enabled: _controller.hasNextChapter,
                        onTap: _nextChapter,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _MenuAction extends StatelessWidget {
  const _MenuAction({
    required this.icon,
    required this.label,
    required this.palette,
    required this.onTap,
    this.enabled = true,
  });

  final IconData icon;
  final String label;
  final ReaderPalette palette;
  final VoidCallback onTap;
  final bool enabled;

  @override
  Widget build(BuildContext context) {
    final Color color = enabled ? palette.foreground : palette.secondary;
    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTap: enabled ? onTap : null,
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 6),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: <Widget>[
            Icon(icon, size: 20, color: color),
            const SizedBox(height: 4),
            Text(label, style: TextStyle(fontSize: 11, color: color)),
          ],
        ),
      ),
    );
  }
}
