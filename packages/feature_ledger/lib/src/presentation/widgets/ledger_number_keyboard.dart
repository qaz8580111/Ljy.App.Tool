import 'package:material_ui/material_ui.dart';

import '../../utils/ledger_theme.dart';

/// 记账数字键盘：4 列布局，第 4 列上方是跨两行的「确认」。
///
/// 原版存在「+ / -」无效键与重复「确认」，这里按文档修正后的布局实现。
class LedgerNumberKeyboard extends StatelessWidget {
  const LedgerNumberKeyboard({
    super.key,
    required this.onKey,
    required this.onDelete,
    required this.onConfirm,
  });

  final ValueChanged<String> onKey;
  final VoidCallback onDelete;
  final VoidCallback onConfirm;

  static const double _gap = 5;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(10),
      decoration: const BoxDecoration(
        color: LedgerColors.card,
        boxShadow: LedgerShadows.keyboard,
      ),
      child: LayoutBuilder(
        builder: (BuildContext context, BoxConstraints constraints) {
          final double keyW = (constraints.maxWidth - _gap * 3) / 4;
          final double confirmH = LedgerSize.keyH * 2 + _gap;

          Widget key(
            String label, {
            VoidCallback? onTap,
            Color background = LedgerColors.keyBg,
            Color foreground = LedgerColors.textPrimary,
            IconData? icon,
            double? width,
            double? height,
          }) {
            return GestureDetector(
              behavior: HitTestBehavior.opaque,
              onTap: onTap,
              child: Container(
                width: width ?? keyW,
                height: height ?? LedgerSize.keyH,
                alignment: Alignment.center,
                decoration: BoxDecoration(
                  color: background,
                  borderRadius: BorderRadius.circular(LedgerSpace.radiusS),
                ),
                child: icon != null
                    ? Icon(icon, size: 18, color: foreground)
                    : Text(
                        label,
                        style: TextStyle(
                          fontSize: 16,
                          fontWeight: FontWeight.w500,
                          color: foreground,
                        ),
                      ),
              ),
            );
          }

          return Column(
            mainAxisSize: MainAxisSize.min,
            children: <Widget>[
              Row(
                children: <Widget>[
                  key('1', onTap: () => onKey('1')),
                  const SizedBox(width: _gap),
                  key('2', onTap: () => onKey('2')),
                  const SizedBox(width: _gap),
                  key('3', onTap: () => onKey('3')),
                  const SizedBox(width: _gap),
                  key(
                    '删除',
                    onTap: onDelete,
                    background: LedgerColors.keyDeleteBg,
                    foreground: Colors.white,
                  ),
                ],
              ),
              const SizedBox(height: _gap),
              Row(
                children: <Widget>[
                  Column(
                    children: <Widget>[
                      Row(
                        children: <Widget>[
                          key('4', onTap: () => onKey('4')),
                          const SizedBox(width: _gap),
                          key('5', onTap: () => onKey('5')),
                          const SizedBox(width: _gap),
                          key('6', onTap: () => onKey('6')),
                        ],
                      ),
                      const SizedBox(height: _gap),
                      Row(
                        children: <Widget>[
                          key('7', onTap: () => onKey('7')),
                          const SizedBox(width: _gap),
                          key('8', onTap: () => onKey('8')),
                          const SizedBox(width: _gap),
                          key('9', onTap: () => onKey('9')),
                        ],
                      ),
                    ],
                  ),
                  const SizedBox(width: _gap),
                  key(
                    '确认',
                    onTap: onConfirm,
                    height: confirmH,
                    background: LedgerColors.income,
                    foreground: Colors.white,
                  ),
                ],
              ),
              const SizedBox(height: _gap),
              Row(
                children: <Widget>[
                  key('.', onTap: () => onKey('.')),
                  const SizedBox(width: _gap),
                  key('0', onTap: () => onKey('0')),
                  const SizedBox(width: _gap),
                  key(
                    '',
                    icon: Icons.backspace_outlined,
                    onTap: onDelete,
                    foreground: LedgerColors.textPrimary,
                  ),
                  const SizedBox(width: _gap),
                  SizedBox(width: keyW, height: LedgerSize.keyH),
                ],
              ),
            ],
          );
        },
      ),
    );
  }
}
