import 'package:material_ui/material_ui.dart';

import '../../data/models/reader_config.dart';
import 'reader_palette.dart';

/// 阅读设置弹层：主题、字号、行距、字体与翻页模式。
class ReaderSettingsSheet extends StatefulWidget {
  const ReaderSettingsSheet({
    super.key,
    required this.config,
    required this.palette,
    required this.onChanged,
  });

  final ReaderConfig config;
  final ReaderPalette palette;
  final ValueChanged<ReaderConfig> onChanged;

  static Future<void> show(
    BuildContext context, {
    required ReaderConfig config,
    required ReaderPalette palette,
    required ValueChanged<ReaderConfig> onChanged,
  }) {
    return showModalBottomSheet<void>(
      context: context,
      backgroundColor: palette.menuBackground,
      barrierColor: Colors.black26,
      isScrollControlled: true,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(16)),
      ),
      builder: (_) => ReaderSettingsSheet(
        config: config,
        palette: palette,
        onChanged: onChanged,
      ),
    );
  }

  @override
  State<ReaderSettingsSheet> createState() => _ReaderSettingsSheetState();
}

class _ReaderSettingsSheetState extends State<ReaderSettingsSheet> {
  late ReaderConfig _config = widget.config;

  void _update(ReaderConfig next) {
    setState(() => _config = next.normalized());
    widget.onChanged(_config);
  }

  @override
  Widget build(BuildContext context) {
    final ReaderPalette palette = widget.palette;
    return SafeArea(
      top: false,
      child: ConstrainedBox(
        // 小屏或横屏时内容可滚动，保证底部的阅读方式始终可操作。
        constraints: BoxConstraints(
          maxHeight: MediaQuery.sizeOf(context).height * 0.78,
        ),
        child: SingleChildScrollView(
          padding: const EdgeInsets.fromLTRB(20, 16, 20, 20),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: <Widget>[
              _label('主题', palette),
              const SizedBox(height: 10),
              Row(
                children: <Widget>[
                  for (final ReaderThemeMode mode in ReaderThemeMode.values)
                    Expanded(
                      child: Padding(
                        padding: const EdgeInsets.only(right: 8),
                        child: _ThemeOption(
                          mode: mode,
                          selected: _config.theme == mode,
                          onTap: () => _update(_config.copyWith(theme: mode)),
                        ),
                      ),
                    ),
                ],
              ),
              const SizedBox(height: 20),
              _label('字号 ${_config.fontSize.toStringAsFixed(0)}', palette),
              Slider(
                value: _config.fontSize,
                min: ReaderConfig.minFontSize,
                max: ReaderConfig.maxFontSize,
                divisions: 8,
                label: _config.fontSize.toStringAsFixed(0),
                onChanged: (double value) =>
                    _update(_config.copyWith(fontSize: value)),
              ),
              _label('行距 ${_config.lineHeight.toStringAsFixed(1)}', palette),
              Slider(
                value: _config.lineHeight,
                min: ReaderConfig.minLineHeight,
                max: ReaderConfig.maxLineHeight,
                divisions: 8,
                label: _config.lineHeight.toStringAsFixed(1),
                onChanged: (double value) =>
                    _update(_config.copyWith(lineHeight: value)),
              ),
              const SizedBox(height: 20),
              _label('阅读方式', palette),
              const SizedBox(height: 10),
              Row(
                children: <Widget>[
                  Expanded(
                    child: _Chip(
                      label: '左右翻页',
                      selected: _config.pageMode == ReaderPageMode.slide,
                      palette: palette,
                      expanded: true,
                      onTap: () => _update(
                        _config.copyWith(pageMode: ReaderPageMode.slide),
                      ),
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: _Chip(
                      label: '上下滑动',
                      selected: _config.pageMode == ReaderPageMode.scroll,
                      palette: palette,
                      expanded: true,
                      onTap: () => _update(
                        _config.copyWith(pageMode: ReaderPageMode.scroll),
                      ),
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _label(String text, ReaderPalette palette) {
    return Text(
      text,
      style: TextStyle(
        fontSize: 13,
        fontWeight: FontWeight.w600,
        color: palette.secondary,
      ),
    );
  }
}

class _ThemeOption extends StatelessWidget {
  const _ThemeOption({
    required this.mode,
    required this.selected,
    required this.onTap,
  });

  final ReaderThemeMode mode;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final ReaderPalette target = ReaderPalette.of(mode);
    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTap: onTap,
      child: Container(
        height: 44,
        alignment: Alignment.center,
        decoration: BoxDecoration(
          color: target.background,
          borderRadius: BorderRadius.circular(10),
          border: Border.all(
            color: selected ? const Color(0xFF2F6BFF) : const Color(0x1A000000),
            width: selected ? 1.6 : 0.8,
          ),
        ),
        child: Text(
          _labelOf(mode),
          style: TextStyle(fontSize: 13, color: target.foreground),
        ),
      ),
    );
  }

  String _labelOf(ReaderThemeMode mode) {
    switch (mode) {
      case ReaderThemeMode.white:
        return '白色';
      case ReaderThemeMode.sepia:
        return '米黄';
      case ReaderThemeMode.green:
        return '护眼';
      case ReaderThemeMode.dark:
        return '夜间';
    }
  }
}

class _Chip extends StatelessWidget {
  const _Chip({
    required this.label,
    required this.selected,
    required this.palette,
    required this.onTap,
    this.expanded = false,
  });

  final String label;
  final bool selected;
  final ReaderPalette palette;
  final VoidCallback onTap;
  final bool expanded;

  @override
  Widget build(BuildContext context) {
    final Widget content = Container(
      height: 38,
      padding: const EdgeInsets.symmetric(horizontal: 16),
      alignment: Alignment.center,
      decoration: BoxDecoration(
        color: selected ? const Color(0x1F2F6BFF) : Colors.transparent,
        borderRadius: BorderRadius.circular(9),
        border: Border.all(
          color: selected ? const Color(0xFF2F6BFF) : palette.divider,
          width: selected ? 1.4 : 0.8,
        ),
      ),
      child: Text(
        label,
        style: TextStyle(
          fontSize: 13,
          fontWeight: selected ? FontWeight.w600 : FontWeight.w400,
          color: selected ? const Color(0xFF2F6BFF) : palette.foreground,
        ),
      ),
    );

    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTap: onTap,
      child: expanded
          ? SizedBox(width: double.infinity, child: content)
          : content,
    );
  }
}
