import 'package:material_ui/material_ui.dart';

import '../../data/models/ledger_models.dart';
import '../../utils/ledger_theme.dart';
import 'ledger_icon.dart';

/// 二级分类选择面板：返回选中的子分类，取消则返回 `null`。
Future<LedgerCategoryItem?> showLedgerCategorySheet(
  BuildContext context, {
  required List<LedgerCategoryItem> items,
  required String Function(String raw) iconUrl,
}) {
  return showModalBottomSheet<LedgerCategoryItem>(
    context: context,
    backgroundColor: Colors.transparent,
    barrierColor: LedgerColors.mask,
    builder: (BuildContext sheetContext) {
      final double maxHeight = MediaQuery.sizeOf(sheetContext).height * 0.6;
      return SafeArea(
        top: false,
        child: Container(
          constraints: BoxConstraints(maxHeight: maxHeight),
          decoration: const BoxDecoration(
            color: LedgerColors.card,
            borderRadius: BorderRadius.vertical(top: Radius.circular(12)),
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: <Widget>[
              Padding(
                padding: const EdgeInsets.fromLTRB(
                  LedgerSpace.pageH,
                  14,
                  LedgerSpace.gapL,
                  10,
                ),
                child: Row(
                  children: <Widget>[
                    const Expanded(
                      child: Text(
                        '选择分类',
                        style: TextStyle(
                          fontSize: 16,
                          fontWeight: FontWeight.w500,
                          color: LedgerColors.textPrimary,
                        ),
                      ),
                    ),
                    GestureDetector(
                      onTap: () => Navigator.of(sheetContext).pop(),
                      child: const Icon(
                        Icons.close,
                        size: 20,
                        color: LedgerColors.textHint,
                      ),
                    ),
                  ],
                ),
              ),
              const LedgerDivider(),
              if (items.isEmpty)
                const Padding(
                  padding: EdgeInsets.symmetric(vertical: 40),
                  child: Text(
                    '暂无可选子分类',
                    style: TextStyle(
                      fontSize: 13,
                      color: LedgerColors.textHint,
                    ),
                  ),
                )
              else
                Flexible(
                  child: ListView.separated(
                    shrinkWrap: true,
                    padding: const EdgeInsets.symmetric(vertical: 5),
                    itemCount: items.length,
                    separatorBuilder: (_, _) => const Padding(
                      padding: EdgeInsets.symmetric(
                        horizontal: LedgerSpace.pageH,
                      ),
                      child: LedgerDivider(),
                    ),
                    itemBuilder: (BuildContext context, int index) {
                      final LedgerCategoryItem item = items[index];
                      return InkWell(
                        onTap: () => Navigator.of(sheetContext).pop(item),
                        child: Padding(
                          padding: const EdgeInsets.symmetric(
                            horizontal: LedgerSpace.pageH,
                            vertical: 10,
                          ),
                          child: Row(
                            children: <Widget>[
                              LedgerIcon(
                                url: iconUrl(item.icon),
                                size: 30,
                                radius: 8,
                              ),
                              const SizedBox(width: LedgerSpace.gapM),
                              Expanded(
                                child: Text(
                                  item.name,
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: const TextStyle(
                                    fontSize: 14,
                                    color: LedgerColors.textPrimary,
                                  ),
                                ),
                              ),
                            ],
                          ),
                        ),
                      );
                    },
                  ),
                ),
            ],
          ),
        ),
      );
    },
  );
}
