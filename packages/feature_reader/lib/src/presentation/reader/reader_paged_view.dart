import 'dart:async';

import 'package:material_ui/material_ui.dart';

import '../../data/models/reader_chapter.dart';
import '../../data/models/reader_config.dart';
import '../../domain/reader_paginator.dart';
import 'reader_palette.dart';

/// 翻页能力：由分页视图绑定给页面层，用于点击左右区域翻页。
class ReaderPageTurner {
  const ReaderPageTurner({required this.nextPage, required this.previousPage});

  final VoidCallback nextPage;
  final VoidCallback previousPage;
}

/// 仿真翻页阅读视图：只显示正文页，主动拖过首尾边界时切章。
class ReaderPagedView extends StatefulWidget {
  const ReaderPagedView({
    super.key,
    required this.content,
    required this.config,
    required this.palette,
    required this.chapterLabel,
    required this.restorePageIndex,
    this.openAtLastPage = false,
    required this.onPageChanged,
    required this.onNextChapter,
    required this.onPreviousChapter,
    this.onBindTurner,
  });

  final ReaderChapterContent content;
  final ReaderConfig config;
  final ReaderPalette palette;
  final String chapterLabel;
  final int restorePageIndex;
  final bool openAtLastPage;
  final ValueChanged<int> onPageChanged;
  final Future<bool> Function() onNextChapter;
  final Future<bool> Function() onPreviousChapter;
  final ValueChanged<ReaderPageTurner>? onBindTurner;

  @override
  State<ReaderPagedView> createState() => _ReaderPagedViewState();
}

class _ReaderPagedViewState extends State<ReaderPagedView> {
  static const double _horizontalPadding = 22;
  static const double _verticalPadding = 10;
  static const double _footerHeight = 28;

  PageController? _pageController;
  ReaderPagination? _pagination;
  String? _layoutKey;
  int _currentPage = 0;
  double _edgeDrag = 0;
  bool _startedAtLeadingEdge = false;
  bool _startedAtTrailingEdge = false;
  bool _changingChapter = false;
  bool _initialBindingDone = false;
  static const double _chapterDragThreshold = 48;

  TextStyle get _style => readerReadingStyle(widget.config, widget.palette);

  String get _nextLayoutKey => <String>[
    widget.content.bookId,
    '${widget.content.chapterIndex}',
    '${widget.config.fontSize}',
    '${widget.config.lineHeight}',
  ].join('|');
  @override
  void dispose() {
    _pageController?.dispose();
    super.dispose();
  }

  void _bindTurner() {
    if (_initialBindingDone) return;
    _initialBindingDone = true;
    widget.onBindTurner?.call(
      ReaderPageTurner(nextPage: _nextPage, previousPage: _previousPage),
    );
  }

  void _nextPage() => _turnPage(1);

  void _previousPage() => _turnPage(-1);

  void _turnPage(int delta) {
    final PageController? controller = _pageController;
    final ReaderPagination? pagination = _pagination;
    if (!mounted ||
        _changingChapter ||
        controller == null ||
        !controller.hasClients ||
        pagination == null ||
        pagination.isEmpty) {
      return;
    }
    final int target = (_currentPage + delta).clamp(
      0,
      pagination.pageCount - 1,
    );
    if (target == _currentPage) return;
    unawaited(
      controller.animateToPage(
        target,
        duration: const Duration(milliseconds: 240),
        curve: Curves.easeOutCubic,
      ),
    );
  }

  bool _onScroll(ScrollNotification notification, PageController controller) {
    if (notification.depth != 0 || !identical(controller, _pageController)) {
      return false;
    }
    if (notification is ScrollStartNotification) {
      final ScrollMetrics metrics = notification.metrics;
      _edgeDrag = 0;
      _startedAtLeadingEdge =
          notification.dragDetails != null && metrics.extentBefore < 0.5;
      _startedAtTrailingEdge =
          notification.dragDetails != null && metrics.extentAfter < 0.5;
    } else if (notification is OverscrollNotification &&
        notification.dragDetails != null) {
      final double delta = notification.overscroll;
      if ((delta < 0 && _startedAtLeadingEdge) ||
          (delta > 0 && _startedAtTrailingEdge)) {
        _edgeDrag += delta;
      }
    } else if (notification is ScrollUpdateNotification &&
        notification.dragDetails != null) {
      _edgeDrag = 0;
    } else if (notification is ScrollEndNotification) {
      final double drag = _edgeDrag;
      _edgeDrag = 0;
      _startedAtLeadingEdge = false;
      _startedAtTrailingEdge = false;
      if (!_changingChapter && drag.abs() >= _chapterDragThreshold) {
        // 一次手势只切一章；从倒数第二页滑到末页不算切章。
        scheduleMicrotask(() {
          if (mounted && identical(controller, _pageController)) {
            unawaited(_switchChapter(previous: drag < 0));
          }
        });
      }
    }
    return false;
  }

  Future<void> _switchChapter({required bool previous}) async {
    if (_changingChapter) return;
    _changingChapter = true;
    bool switched = false;
    try {
      switched = await (previous
          ? widget.onPreviousChapter()
          : widget.onNextChapter());
    } finally {
      // 成功时由新章节的视图接管，旧视图不再响应手势。
      if (!switched) _changingChapter = false;
    }
  }

  void _onPageChanged(int page, PageController controller) {
    if (_changingChapter ||
        !identical(controller, _pageController) ||
        page == _currentPage) {
      return;
    }
    setState(() => _currentPage = page);
    widget.onPageChanged(page);
  }

  @override
  Widget build(BuildContext context) {
    _bindTurner();
    return LayoutBuilder(
      builder: (BuildContext context, BoxConstraints constraints) {
        final Size textSize = Size(
          constraints.maxWidth - _horizontalPadding * 2,
          constraints.maxHeight - _verticalPadding * 2 - _footerHeight,
        );
        _ensurePagination(textSize);

        final ReaderPagination pagination = _pagination!;
        final PageController controller = _pageController!;
        return Column(
          children: <Widget>[
            Expanded(
              child: NotificationListener<ScrollNotification>(
                onNotification: (notification) =>
                    _onScroll(notification, controller),
                child: PageView.builder(
                  key: ObjectKey(controller),
                  controller: controller,
                  // 统一边界行为：只收集手指拖动的 Overscroll，不把 iOS 回弹当成切章。
                  physics: const ClampingScrollPhysics(
                    parent: AlwaysScrollableScrollPhysics(),
                  ),
                  itemCount: pagination.isEmpty ? 1 : pagination.pageCount,
                  onPageChanged: (page) => _onPageChanged(page, controller),
                  itemBuilder: (BuildContext context, int index) {
                    if (pagination.isEmpty) {
                      return const Center(child: Text('本章暂无正文'));
                    }
                    final ReaderPageSlice slice = pagination.pages[index];
                    return Padding(
                      padding: const EdgeInsets.symmetric(
                        horizontal: _horizontalPadding,
                        vertical: _verticalPadding,
                      ),
                      child: Align(
                        alignment: Alignment.topLeft,
                        child: Text(slice.text, style: _style),
                      ),
                    );
                  },
                ),
              ),
            ),
            SizedBox(
              height: _footerHeight,
              child: Padding(
                padding: const EdgeInsets.symmetric(
                  horizontal: _horizontalPadding,
                ),
                child: Row(
                  children: <Widget>[
                    Expanded(
                      child: Text(
                        widget.chapterLabel,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          fontSize: 12,
                          color: widget.palette.secondary,
                        ),
                      ),
                    ),
                    Text(
                      pagination.isEmpty
                          ? '0/0'
                          : '${_currentPage + 1}/${pagination.pageCount}',
                      style: TextStyle(
                        fontSize: 12,
                        color: widget.palette.secondary,
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ],
        );
      },
    );
  }

  void _ensurePagination(Size size) {
    final String key =
        '$_nextLayoutKey|${size.width.toStringAsFixed(1)}'
        '|${size.height.toStringAsFixed(1)}';
    if (_pagination != null &&
        _layoutKey == key &&
        _pageController != null &&
        size.width > 0 &&
        size.height > 0) {
      return;
    }

    final ReaderPagination pagination = ReaderPaginator.paginate(
      paragraphs: widget.content.paragraphs,
      style: _style,
      size: size,
    );

    final int maxPage = pagination.isEmpty ? 0 : pagination.pageCount - 1;
    final bool openAtEnd = _pagination == null && widget.openAtLastPage;
    final int initialPage = openAtEnd
        ? maxPage
        : (_pagination == null ? widget.restorePageIndex : _currentPage).clamp(
            0,
            maxPage,
          );

    final PageController? old = _pageController;
    if (old != null) {
      WidgetsBinding.instance.addPostFrameCallback((_) => old.dispose());
    }

    _pagination = pagination;
    _layoutKey = key;
    final PageController controller = PageController(
      initialPage: initialPage,
      keepPage: false,
    );
    _pageController = controller;
    _currentPage = initialPage;
    if (openAtEnd || initialPage != widget.restorePageIndex) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted && identical(_pageController, controller)) {
          widget.onPageChanged(_currentPage);
        }
      });
    }
  }
}
