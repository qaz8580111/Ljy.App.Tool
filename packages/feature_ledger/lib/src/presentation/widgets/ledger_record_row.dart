import 'package:material_ui/material_ui.dart';

import '../../data/models/ledger_models.dart';
import '../../utils/ledger_amount.dart';
import '../../utils/ledger_theme.dart';
import '../../utils/ledger_user.dart';
import 'ledger_icon.dart';

/// 账单行：左滑露出「删除」，点按进详情。
///
/// 展开状态由父级统一管理（同一时刻只允许一行展开）。
class LedgerRecordRow extends StatelessWidget {
  const LedgerRecordRow({
    super.key,
    required this.item,
    required this.iconUrl,
    required this.open,
    required this.onToggle,
    required this.onTap,
    required this.onDelete,
  });

  final LedgerRecordItem item;
  final String iconUrl;
  final bool open;
  final ValueChanged<bool> onToggle;
  final VoidCallback onTap;
  final VoidCallback onDelete;

  @override
  Widget build(BuildContext context) {
    return Stack(
      children: <Widget>[
        Positioned.fill(
          child: Align(
            alignment: Alignment.centerRight,
            child: GestureDetector(
              behavior: HitTestBehavior.opaque,
              onTap: () {
                onToggle(false);
                onDelete();
              },
              child: Container(
                width: LedgerSize.swipeWidth,
                alignment: Alignment.center,
                color: LedgerColors.danger,
                child: const Text(
                  '删除',
                  style: TextStyle(fontSize: 14, color: Colors.white),
                ),
              ),
            ),
          ),
        ),
        TweenAnimationBuilder<double>(
          tween: Tween<double>(begin: 0, end: open ? 1 : 0),
          duration: const Duration(milliseconds: 300),
          curve: Curves.easeOut,
          builder: (BuildContext context, double value, Widget? child) {
            return Transform.translate(
              offset: Offset(-LedgerSize.swipeWidth * value, 0),
              child: child,
            );
          },
          child: GestureDetector(
            behavior: HitTestBehavior.opaque,
            onHorizontalDragEnd: (DragEndDetails details) {
              final double velocity = details.primaryVelocity ?? 0;
              if (velocity < -120) {
                onToggle(true);
              } else if (velocity > 120) {
                onToggle(false);
              }
            },
            onTap: () {
              if (open) {
                onToggle(false);
                return;
              }
              onTap();
            },
            child: Container(
              height: LedgerSize.recordRowH,
              color: LedgerColors.card,
              padding: const EdgeInsets.symmetric(horizontal: 12),
              child: Row(
                children: <Widget>[
                  LedgerIcon(
                    url: iconUrl,
                    size: LedgerSize.recordIcon,
                    radius: 8,
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Column(
                      mainAxisAlignment: MainAxisAlignment.center,
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: <Widget>[
                        Text(
                          item.category,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(
                            fontSize: 14,
                            color: LedgerColors.textPrimary,
                          ),
                        ),
                        if (_subtitle.isNotEmpty) ...<Widget>[
                          const SizedBox(height: 2),
                          Text(
                            _subtitle,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(
                              fontSize: 11,
                              color: LedgerColors.textHint,
                            ),
                          ),
                        ],
                      ],
                    ),
                  ),
                  const SizedBox(width: 10),
                  ConstrainedBox(
                    constraints: const BoxConstraints(minWidth: 60),
                    child: Text(
                      '${item.isExpense ? '-' : '+'}${ledgerMoney(item.amount)}',
                      textAlign: TextAlign.right,
                      style: TextStyle(
                        fontSize: 16,
                        fontWeight: FontWeight.w500,
                        color: LedgerColors.amount(item.isExpense),
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ],
    );
  }

  /// 副标题规则（文档 4.4）：记录人不是当前用户时才展示记录人。
  String get _subtitle {
    final String user = item.createUser.trim();
    final String remark = item.remark.trim();
    final bool fromOther = user.isNotEmpty && user != ledgerCurrentUserName;
    if (fromOther && remark.isNotEmpty) return '$user：$remark';
    if (remark.isNotEmpty) return remark;
    if (fromOther) return user;
    return '';
  }
}
