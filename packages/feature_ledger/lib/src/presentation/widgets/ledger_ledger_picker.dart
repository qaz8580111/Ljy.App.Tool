import 'package:material_ui/material_ui.dart';

import '../../utils/ledger_theme.dart';

/// 账本选择列表：首页用作头部下拉，图表 / 记账页用作底部面板内容。
class LedgerPickerList extends StatelessWidget {
  const LedgerPickerList({
    super.key,
    required this.ledgers,
    required this.current,
    required this.onSelect,
    this.maxHeight,
  });

  final List<String> ledgers;
  final String current;
  final ValueChanged<String> onSelect;
  final double? maxHeight;

  @override
  Widget build(BuildContext context) {
    final Widget content = ledgers.isEmpty
        ? const Padding(
            padding: EdgeInsets.symmetric(vertical: 24),
            child: Text(
              '暂无账本',
              textAlign: TextAlign.center,
              style: TextStyle(fontSize: 14, color: LedgerColors.textHint),
            ),
          )
        : ListView.separated(
            shrinkWrap: true,
            padding: EdgeInsets.zero,
            itemCount: ledgers.length,
            separatorBuilder: (BuildContext context, int index) =>
                const Divider(height: 0.5, color: LedgerColors.divider),
            itemBuilder: (BuildContext context, int index) {
              final String name = ledgers[index];
              final bool active = name == current;
              return GestureDetector(
                behavior: HitTestBehavior.opaque,
                onTap: () => onSelect(name),
                child: Container(
                  height: 48,
                  padding: const EdgeInsets.symmetric(
                    horizontal: LedgerSpace.cardPad,
                  ),
                  alignment: Alignment.centerLeft,
                  child: Row(
                    children: <Widget>[
                      Expanded(
                        child: Text(
                          name,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                            fontSize: 15,
                            color: active
                                ? LedgerColors.primary
                                : LedgerColors.textPrimary,
                            fontWeight: active
                                ? FontWeight.w500
                                : FontWeight.w400,
                          ),
                        ),
                      ),
                      if (active)
                        const Icon(
                          Icons.check_rounded,
                          size: 18,
                          color: LedgerColors.primary,
                        ),
                    ],
                  ),
                ),
              );
            },
          );

    return ConstrainedBox(
      constraints: BoxConstraints(maxHeight: maxHeight ?? 280),
      child: content,
    );
  }
}

/// 底部「选择账本」面板：返回选中的账本名，取消返回 null。
Future<String?> showLedgerPickerSheet(
  BuildContext context, {
  required List<String> ledgers,
  required String current,
}) {
  return showModalBottomSheet<String>(
    context: context,
    backgroundColor: Colors.transparent,
    barrierColor: LedgerColors.mask,
    builder: (BuildContext context) {
      final double maxHeight = MediaQuery.sizeOf(context).height * 0.6;
      return Container(
        constraints: BoxConstraints(maxHeight: maxHeight),
        decoration: const BoxDecoration(
          color: LedgerColors.card,
          borderRadius: BorderRadius.vertical(top: Radius.circular(10)),
        ),
        child: SafeArea(
          top: false,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: <Widget>[
              SizedBox(
                height: 44,
                child: Row(
                  children: <Widget>[
                    const SizedBox(width: LedgerSpace.cardPad),
                    const Expanded(
                      child: Text(
                        '选择账本',
                        style: TextStyle(
                          fontSize: 16,
                          fontWeight: FontWeight.w500,
                          color: LedgerColors.textPrimary,
                        ),
                      ),
                    ),
                    IconButton(
                      onPressed: () => Navigator.of(context).pop(),
                      icon: const Icon(
                        Icons.close_rounded,
                        size: 20,
                        color: LedgerColors.textHint,
                      ),
                    ),
                  ],
                ),
              ),
              const Divider(height: 0.5, color: LedgerColors.divider),
              Flexible(
                child: LedgerPickerList(
                  ledgers: ledgers,
                  current: current,
                  onSelect: (String name) => Navigator.of(context).pop(name),
                ),
              ),
            ],
          ),
        ),
      );
    },
  );
}
