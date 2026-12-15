import 'package:material_ui/material_ui.dart';

import '../../utils/ledger_theme.dart';

/// 支出 / 收入切换：记账页用主色，图表页用收入色，其余交互一致。
class LedgerTypeSwitch extends StatelessWidget {
  const LedgerTypeSwitch({
    super.key,
    required this.isExpense,
    required this.onChanged,
    this.activeColor = LedgerColors.primary,
    this.itemHeight = 38,
    this.radius = LedgerSpace.radiusS,
    this.margin = const EdgeInsets.symmetric(horizontal: 15, vertical: 10),
    this.fontSize = 16,
  });

  final bool isExpense;
  final ValueChanged<bool> onChanged;
  final Color activeColor;
  final double itemHeight;
  final double radius;
  final EdgeInsets margin;
  final double fontSize;

  @override
  Widget build(BuildContext context) {
    return Container(
      height: itemHeight,
      margin: margin,
      decoration: BoxDecoration(
        color: LedgerColors.card,
        borderRadius: BorderRadius.circular(radius),
        boxShadow: LedgerShadows.card,
      ),
      child: Row(
        children: <Widget>[
          Expanded(child: _item(context, '支出', isExpense, true)),
          Expanded(child: _item(context, '收入', !isExpense, false)),
        ],
      ),
    );
  }

  Widget _item(BuildContext context, String label, bool active, bool expense) {
    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTap: () {
        if (active) return;
        onChanged(expense);
      },
      child: Container(
        height: itemHeight,
        alignment: Alignment.center,
        decoration: BoxDecoration(
          color: active ? activeColor : Colors.transparent,
          borderRadius: BorderRadius.circular(radius),
        ),
        child: Text(
          label,
          style: TextStyle(
            fontSize: fontSize,
            fontWeight: FontWeight.w500,
            color: active ? Colors.white : LedgerColors.textSecondary,
          ),
        ),
      ),
    );
  }
}

/// 周 / 月 / 年 / 总 时间范围切换。
class LedgerTimeSwitch extends StatelessWidget {
  const LedgerTimeSwitch({
    super.key,
    required this.labels,
    required this.index,
    required this.onChanged,
  });

  final List<String> labels;
  final int index;
  final ValueChanged<int> onChanged;

  @override
  Widget build(BuildContext context) {
    return Container(
      height: 36,
      decoration: BoxDecoration(
        color: LedgerColors.card,
        borderRadius: BorderRadius.circular(LedgerSpace.radiusM),
        boxShadow: LedgerShadows.card,
      ),
      child: Row(
        children: <Widget>[
          for (int i = 0; i < labels.length; i++)
            Expanded(
              child: GestureDetector(
                behavior: HitTestBehavior.opaque,
                onTap: () {
                  if (i == index) return;
                  onChanged(i);
                },
                child: Container(
                  alignment: Alignment.center,
                  decoration: BoxDecoration(
                    color: i == index
                        ? LedgerColors.primary
                        : Colors.transparent,
                    borderRadius: BorderRadius.circular(LedgerSpace.radiusM),
                  ),
                  child: Text(
                    labels[i],
                    style: TextStyle(
                      fontSize: 14,
                      color: i == index
                          ? Colors.white
                          : LedgerColors.textSecondary,
                    ),
                  ),
                ),
              ),
            ),
        ],
      ),
    );
  }
}
