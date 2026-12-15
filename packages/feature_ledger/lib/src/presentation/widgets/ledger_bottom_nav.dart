import 'package:material_ui/material_ui.dart';

import '../../utils/ledger_theme.dart';

/// 记账模块底部导航：首页 / 记一笔（中间凸起按钮）/ 图表。
class LedgerBottomNav extends StatelessWidget {
  const LedgerBottomNav({
    super.key,
    required this.activeIndex,
    required this.onSelect,
    required this.onAdd,
  });

  /// 0 = 首页，1 = 图表。
  final int activeIndex;
  final ValueChanged<int> onSelect;
  final VoidCallback onAdd;

  @override
  Widget build(BuildContext context) {
    return Container(
      height: LedgerSize.navBarH,
      decoration: const BoxDecoration(
        color: LedgerColors.card,
        boxShadow: LedgerShadows.navBar,
      ),
      child: Stack(
        clipBehavior: Clip.none,
        alignment: Alignment.center,
        children: <Widget>[
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceAround,
            children: <Widget>[
              Expanded(
                child: _NavItem(
                  icon: Icons.currency_yen_rounded,
                  label: '首页',
                  active: activeIndex == 0,
                  onTap: () => onSelect(0),
                ),
              ),
              // 给中间的凸起按钮留位，避免两个 Tab 挤在一起。
              const SizedBox(width: 72),
              Expanded(
                child: _NavItem(
                  icon: Icons.bar_chart_rounded,
                  label: '图表',
                  active: activeIndex == 1,
                  onTap: () => onSelect(1),
                ),
              ),
            ],
          ),
          Positioned(top: -15, child: _AddButton(onTap: onAdd)),
        ],
      ),
    );
  }
}

class _NavItem extends StatelessWidget {
  const _NavItem({
    required this.icon,
    required this.label,
    required this.active,
    required this.onTap,
  });

  final IconData icon;
  final String label;
  final bool active;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final Color color = active
        ? LedgerColors.primary
        : LedgerColors.textSecondary;
    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTap: onTap,
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        mainAxisSize: MainAxisSize.min,
        children: <Widget>[
          Icon(icon, size: 20, color: color),
          const SizedBox(height: 2),
          Text(
            label,
            style: TextStyle(
              fontSize: 10,
              color: color,
              fontWeight: active ? FontWeight.w500 : FontWeight.w400,
            ),
          ),
        ],
      ),
    );
  }
}

class _AddButton extends StatefulWidget {
  const _AddButton({required this.onTap});

  final VoidCallback onTap;

  @override
  State<_AddButton> createState() => _AddButtonState();
}

class _AddButtonState extends State<_AddButton> {
  bool _pressed = false;

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTapDown: (_) => setState(() => _pressed = true),
      onTapCancel: () => setState(() => _pressed = false),
      onTapUp: (_) => setState(() => _pressed = false),
      onTap: widget.onTap,
      child: AnimatedScale(
        scale: _pressed ? 0.95 : 1,
        duration: const Duration(milliseconds: 120),
        child: Container(
          width: 52,
          height: 52,
          decoration: BoxDecoration(
            shape: BoxShape.circle,
            gradient: LedgerColors.primaryGradient,
            boxShadow: <BoxShadow>[
              BoxShadow(
                color: LedgerColors.primary.withValues(alpha: 0.4),
                blurRadius: 4,
                offset: const Offset(0, 2),
              ),
            ],
          ),
          child: const Icon(Icons.add_rounded, size: 28, color: Colors.white),
        ),
      ),
    );
  }
}
