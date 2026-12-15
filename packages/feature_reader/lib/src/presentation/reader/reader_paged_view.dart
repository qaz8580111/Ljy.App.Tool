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

/// 仿真翻页阅读视图：左右滑动分页，首尾哨兵页触发切章。
class ReaderPagedView extends StatefulWidget {
  const ReaderPagedView({
    super.key,
    required this.content,
    required this.config,
    required this.palette,
    required this.chapterLabel,
    required this.restorePageIndex,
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
  bool _enterAtLastPage = false;
  bool _changingChapter = false;
  bool _suppressCallback = false;
  bool _initialBindingDone = false;

  TextStyle get _style => readerReadingStyle(widget.config, widget.palette);

  String get _nextLayoutKey => <String>[
        widget.content.bookId,
        '${widget.content.chapterIndex}',
        '${widget.config.fontSize}',
        '${widget.config.lineHeight}',
      ].join('|');
  @override
  void didUpdateWidget(covariant ReaderPagedView oldWidget) {
    super.didUpdateWidget(oldWidget);
    final bool chapterChanged =
        oldWidget.content.bookId != widget.content.bookId ||
            oldWidget.content.chapterIndex != widget.content.chapterIndex;
    if (chapterChanged) {
      _changingChapter = false;
      _currentPage = 0;
    }
    if (chapterChanged || oldWidget.config != widget.config) {
      _resetPagination();
    }
  }

  void _resetPagination() {
    final PageController? old = _pageController;
    _pageController = null;
    _pagination = null;
    _layoutKey = null;
    if (old != null) {
      WidgetsBinding.instance.addPostFrameCallback((_) => old.dispose());
    }
  }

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

  void _nextPage() {
    final PageController? controller = _pageController;
    final ReaderPagination? pagination = _pagination;
    if (controller == null || pagination == null) return;
    final int total = pagination.pageCount + 2;
    final int target = (_currentPage + 1).clamp(1, total - 2);
    if (target == _currentPage) return;
    _suppressCallback = true;
    controller
        .animateToPage(
          target,
          duration: const Duration(milliseconds: 240),
          curve: Curves.easeOutCubic,
        )
        .whenComplete(() => _suppressCallback = false);
  }

  void _previousPage() {
    final PageController? controller = _pageController;
    final ReaderPagination? pagination = _pagination;
    if (controller == null || pagination == null) return;
    final int target = (_currentPage - 1).clamp(1, pagination.pageCount);
    if (target == _currentPage) return;
    _suppressCallback = true;
    controller
        .animateToPage(
          target,
          duration: const Duration(milliseconds: 240),
          curve: Curves.easeOutCubic,
        )
        .whenComplete(() => _suppressCallback = false);
  }

  Future<void> _triggerNextChapter() async {
    if (_changingChapter) return;
    _changingChapter = true;
    _enterAtLastPage = false;
    final bool ok = await widget.onNextChapter();
    _changingChapter = false;
    if (!ok && mounted) {
      _jumpToPage(_pagination?.pageCount ?? 1);
    }
  }

  Future<void> _triggerPreviousChapter() async {
    if (_changingChapter) return;
    _changingChapter = true;
    _enterAtLastPage = true;
    final bool ok = await widget.onPreviousChapter();
    _changingChapter = false;
    if (!ok && mounted) {
      _enterAtLastPage = false;
      _jumpToPage(1);
    }
  }

  void _jumpToPage(int page) {
    final PageController? controller = _pageController;
    if (controller == null || !controller.hasClients) return;
    _suppressCallback = true;
    controller.jumpToPage(page);
    unawaited(
      Future<void>.delayed(
        const Duration(milliseconds: 80),
        () => _suppressCallback = false,
      ),
    );
    _currentPage = page - 1;
    setState(() {});
  }

  void _onPageChanged(int rawPage) {
    final ReaderPagination? pagination = _pagination;
    if (pagination == null) return;
    if (_suppressCallback) return;

    if (rawPage == 0) {
      unawaited(_triggerPreviousChapter());
      return;
    }
    if (rawPage == pagination.pageCount + 1) {
      unawaited(_triggerNextChapter());
      return;
    }

    _enterAtLastPage = false;
    _currentPage = rawPage - 1;
    widget.onPageChanged(_currentPage);
    setState(() {});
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
        final int totalPages = pagination.pageCount + 2;

        return Column(
          children: <Widget>[
            Expanded(
              child: PageView.builder(
                controller: controller,
                itemCount: totalPages,
                onPageChanged: _onPageChanged,
                itemBuilder: (BuildContext context, int index) {
                  if (index == 0 || index == totalPages - 1) {
                    return Center(
                      child: Text(
                        index == 0 ? '已经是第一章' : '已经是最后一章',
                        style: TextStyle(
                          fontSize: 13,
                          color: widget.palette.secondary,
                        ),
                      ),
                    );
                  }
                  final ReaderPageSlice slice = pagination.pages[index - 1];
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
                      '${_currentPage + 1}/${pagination.pageCount}',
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
    final String key = '$_nextLayoutKey|${size.width.toStringAsFixed(1)}'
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

    final int maxPage =
        pagination.pageCount == 0 ? 0 : pagination.pageCount - 1;
    final int basePage = _pagination == null
        ? widget.restorePageIndex.clamp(0, maxPage)
        : _currentPage.clamp(0, maxPage);

    final int initialRawPage;
    if (pagination.isEmpty) {
      initialRawPage = 1;
    } else if (_enterAtLastPage) {
      initialRawPage = pagination.pageCount;
    } else {
      initialRawPage = basePage + 1;
    }
    _enterAtLastPage = false;

    final PageController? old = _pageController;
    if (old != null) {
      WidgetsBinding.instance.addPostFrameCallback((_) => old.dispose());
    }

    _pagination = pagination;
    _layoutKey = key;
    _pageController = PageController(initialPage: initialRawPage);
    _currentPage = (initialRawPage - 1).clamp(0, maxPage);
  }
}
