import 'package:material_ui/material_ui.dart';

/// 软考模块统一视觉语言：与主站品牌蓝保持一致，状态色独立定义。
abstract final class SePalette {
  static const Color primary = Color(0xFF2F6BFF);
  static const Color success = Color(0xFF12946F);
  static const Color danger = Color(0xFFE5484D);
  static const Color warning = Color(0xFFF59E0B);

  static const Color ink = Color(0xFF1D2129);
  static const Color subInk = Color(0xFF6B7280);
  static const Color line = Color(0xFFE5E7EB);
  static const Color surface = Color(0xFFF7F8FA);

  static const Color primarySoft = Color(0x142F6BFF);
  static const Color successSoft = Color(0x1412946F);
  static const Color dangerSoft = Color(0x14E5484D);
  static const Color warningSoft = Color(0x14F59E0B);
}

/// 题目 / 记录通用标签，避免每个页面重复写 Chip 样式。
class SeTag extends StatelessWidget {
  const SeTag(
    this.text, {
    super.key,
    this.color = SePalette.primary,
    this.background,
    this.icon,
  });

  final String text;
  final Color color;
  final Color? background;
  final IconData? icon;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
      decoration: BoxDecoration(
        color: background ?? color.withValues(alpha: 0.08),
        borderRadius: BorderRadius.circular(6),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: <Widget>[
          if (icon != null) ...<Widget>[
            Icon(icon, size: 12, color: color),
            const SizedBox(width: 3),
          ],
          Flexible(
            child: Text(
              text,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                fontSize: 11,
                height: 1.2,
                color: color,
                fontWeight: FontWeight.w500,
              ),
            ),
          ),
        ],
      ),
    );
  }
}
