import 'package:flutter/widgets.dart';

import '../../data/models/reader_chapter.dart';
import '../../data/models/reader_config.dart';
import 'reader_palette.dart';

/// 滚动阅读视图：整章连续排版，滚动结束回写进度。
///
/// 切章由菜单（上一章 / 下一章）与目录抽屉负责；页尾不再放按钮，
/// 因为阅读页顶层的点击手势层会拦截正文区域的点击。
class ReaderScrollView extends StatefulWidget {
  const ReaderScrollView({
    super.key,
    required this.content,
    required this.config,
    required this.palette,
    required this.chapterLabel,
    required this.restoreOffset,
    required this.onOffsetChanged,
  });

  final ReaderChapterContent content;
  final ReaderConfig config;
  final ReaderPalette palette;
  final String chapterLabel;
  final double restoreOffset;
  final ValueChanged<double> onOffsetChanged;

  @override
  State<ReaderScrollView> createState() => _ReaderScrollViewState();
}

class _ReaderScrollViewState extends State<ReaderScrollView> {
  static const String _indent = '\u3000\u3000';
  static const double _horizontalPadding = 22;
  static const double _footerHeight = 28;

  ScrollController? _controller;
  String? _restoreKey;

  /// 本章阅读进度（0~1），只驱动底部进度文字，不重建正文。
  final ValueNotifier<double> _progress = ValueNotifier<double>(0);

  TextStyle get _style => readerReadingStyle(widget.config, widget.palette);

  @override
  void didUpdateWidget(covariant ReaderScrollView oldWidget) {
    super.didUpdateWidget(oldWidget);
    final bool chapterChanged =
        oldWidget.content.bookId != widget.content.bookId ||
        oldWidget.content.chapterIndex != widget.content.chapterIndex;
    if (chapterChanged) {
      _restoreKey = null;
      final ScrollController? old = _controller;
      _controller = null;
      if (old != null) {
        WidgetsBinding.instance.addPostFrameCallback((_) => old.dispose());
      }
    }
  }

  @override
  void dispose() {
    _progress.dispose();
    _controller?.dispose();
    super.dispose();
  }

  ScrollController _ensureController() {
    final String key =
        '${widget.content.bookId}#${widget.content.chapterIndex}';
    final ScrollController? existing = _controller;
    if (existing != null && _restoreKey == key) return existing;

    existing?.dispose();
    final ScrollController created = ScrollController(
      initialScrollOffset: widget.restoreOffset <= 0 ? 0 : widget.restoreOffset,
    );
    created.addListener(() => _syncProgress(created));
    _controller = created;
    _restoreKey = key;
    // 首帧布局完成后补一次：恢复阅读位置时进度条要立刻正确。
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted && identical(_controller, created)) _syncProgress(created);
    });
    return created;
  }

  void _syncProgress(ScrollController controller) {
    if (!controller.hasClients) return;
    final double max = controller.position.maxScrollExtent;
    final double value =
        max <= 0 ? 0 : (controller.offset / max).clamp(0.0, 1.0);
    if (_progress.value != value) _progress.value = value;
  }

  void _persistOffset(ScrollController controller) {
    if (!controller.hasClients) return;
    widget.onOffsetChanged(controller.offset);
  }

  @override
  Widget build(BuildContext context) {
    final ScrollController controller = _ensureController();
    final List<String> paragraphs = widget.content.paragraphs;

    // 底部常驻信息栏与上下分页视图保持一致：左侧章节名，右侧本章进度。
    return Column(
      children: <Widget>[
        Expanded(
          child: NotificationListener<ScrollEndNotification>(
            onNotification: (ScrollEndNotification notification) {
              _persistOffset(controller);
              return false;
            },
            child: ListView(
              controller: controller,
              padding: const EdgeInsets.fromLTRB(22, 12, 22, 40),
              children: <Widget>[
                for (final String paragraph in paragraphs)
                  Padding(
                    padding: const EdgeInsets.only(bottom: 14),
                    child: Text('$_indent$paragraph', style: _style),
                  ),
              ],
            ),
          ),
        ),
        _buildFooter(),
      ],
    );
  }

  Widget _buildFooter() {
    final TextStyle style = TextStyle(
      fontSize: 12,
      color: widget.palette.secondary,
    );
    return SizedBox(
      height: _footerHeight,
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: _horizontalPadding),
        child: Row(
          children: <Widget>[
            Expanded(
              child: Text(
                widget.chapterLabel,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: style,
              ),
            ),
            ValueListenableBuilder<double>(
              valueListenable: _progress,
              builder: (BuildContext context, double value, Widget? _) => Text(
                '${(value * 100).round()}%',
                style: style,
              ),
            ),
          ],
        ),
      ),
    );
  }
}
