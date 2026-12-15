import 'package:flutter/widgets.dart';

import '../../data/models/reader_chapter.dart';
import 'reader_palette.dart';

/// 目录抽屉：当前章高亮，打开时自动滚动到当前章，点击后回调并关闭。
class ReaderChapterDrawer extends StatefulWidget {
  const ReaderChapterDrawer({
    super.key,
    required this.chapters,
    required this.currentIndex,
    required this.palette,
    required this.onSelect,
    required this.onClose,
    this.openToken = 0,
  });

  final List<ReaderChapter> chapters;
  final int currentIndex;
  final ReaderPalette palette;
  final ValueChanged<int> onSelect;
  final VoidCallback onClose;

  /// 每次打开目录递增，用于触发重新定位（章内翻页不改变它）。
  final int openToken;

  @override
  State<ReaderChapterDrawer> createState() => _ReaderChapterDrawerState();
}

class _ReaderChapterDrawerState extends State<ReaderChapterDrawer> {
  /// 行高固定，才能用偏移公式精确定位当前章。
  static const double _itemExtent = 46;

  /// 定位时在当前章上方留两行，避免贴顶。
  static const int _leadingRows = 2;

  late final ScrollController _scrollController = ScrollController(
    initialScrollOffset: _offsetOf(widget.currentIndex),
  );
  int _appliedToken = 0;

  @override
  void initState() {
    super.initState();
    _appliedToken = widget.openToken;
  }

  @override
  void didUpdateWidget(covariant ReaderChapterDrawer oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.openToken != _appliedToken) {
      _appliedToken = widget.openToken;
      _scrollToCurrent();
    }
  }

  double _offsetOf(int index) {
    final double raw = (index - _leadingRows) * _itemExtent;
    return raw < 0 ? 0 : raw;
  }

  void _scrollToCurrent() {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted || !_scrollController.hasClients) return;
      final ScrollPosition position = _scrollController.position;
      final double target = _offsetOf(widget.currentIndex)
          .clamp(0.0, position.maxScrollExtent)
          .toDouble();
      if (position.pixels != target) {
        _scrollController.jumpTo(target);
      }
    });
  }

  @override
  void dispose() {
    _scrollController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final ReaderPalette palette = widget.palette;
    return SizedBox(
      width: 300,
      child: ColoredBox(
        color: palette.menuBackground,
        child: SafeArea(
          child: Column(
            children: <Widget>[
              Padding(
                padding: const EdgeInsets.fromLTRB(18, 14, 10, 10),
                child: Row(
                  children: <Widget>[
                    Expanded(
                      child: Text(
                        '目录 · 共 ${widget.chapters.length} 章',
                        style: TextStyle(
                          fontSize: 15,
                          fontWeight: FontWeight.w600,
                          color: palette.foreground,
                        ),
                      ),
                    ),
                    GestureDetector(
                      behavior: HitTestBehavior.opaque,
                      onTap: widget.onClose,
                      child: Padding(
                        padding: const EdgeInsets.all(6),
                        child: Text(
                          '关闭',
                          style: TextStyle(
                            fontSize: 13,
                            color: palette.secondary,
                          ),
                        ),
                      ),
                    ),
                  ],
                ),
              ),
              Container(height: 0.5, color: palette.divider),
              Expanded(
                child: ListView.builder(
                  controller: _scrollController,
                  itemCount: widget.chapters.length,
                  itemExtent: _itemExtent,
                  itemBuilder: (BuildContext context, int index) {
                    final ReaderChapter chapter = widget.chapters[index];
                    final bool active = index == widget.currentIndex;
                    return GestureDetector(
                      behavior: HitTestBehavior.opaque,
                      onTap: () => widget.onSelect(index),
                      child: Container(
                        padding: const EdgeInsets.symmetric(horizontal: 18),
                        alignment: Alignment.centerLeft,
                        decoration: BoxDecoration(
                          border: Border(
                            bottom: BorderSide(
                              color: palette.divider,
                              width: 0.5,
                            ),
                          ),
                        ),
                        child: Text(
                          chapter.chapterName,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                            fontSize: 14,
                            height: 1.3,
                            fontWeight:
                                active ? FontWeight.w600 : FontWeight.w400,
                            color: active
                                ? const Color(0xFF2F6BFF)
                                : palette.foreground,
                          ),
                        ),
                      ),
                    );
                  },
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
