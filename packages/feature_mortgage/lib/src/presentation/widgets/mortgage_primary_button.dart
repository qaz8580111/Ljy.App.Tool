import 'package:material_ui/material_ui.dart';

import '../../utils/mortgage_theme.dart';

/// 主按钮：渐变胶囊 + 按压缩放 + 加载态，符合 Flutter 的动效习惯。
class MortgagePrimaryButton extends StatefulWidget {
  const MortgagePrimaryButton({
    super.key,
    required this.label,
    required this.onPressed,
    this.loading = false,
  });

  final String label;
  final VoidCallback? onPressed;
  final bool loading;

  @override
  State<MortgagePrimaryButton> createState() => _MortgagePrimaryButtonState();
}

class _MortgagePrimaryButtonState extends State<MortgagePrimaryButton> {
  bool _pressed = false;

  bool get _enabled => widget.onPressed != null && !widget.loading;

  void _setPressed(bool value) {
    if (!_enabled || _pressed == value) return;
    setState(() => _pressed = value);
  }

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTapDown: (_) => _setPressed(true),
      onTapUp: (_) => _setPressed(false),
      onTapCancel: () => _setPressed(false),
      onTap: _enabled ? widget.onPressed : null,
      child: AnimatedScale(
        scale: _pressed ? 0.97 : 1,
        duration: const Duration(milliseconds: 120),
        curve: Curves.easeOut,
        child: AnimatedOpacity(
          opacity: _enabled ? 1 : 0.6,
          duration: const Duration(milliseconds: 160),
          child: Container(
            height: MortgageSize.buttonH,
            alignment: Alignment.center,
            decoration: BoxDecoration(
              gradient: MortgageColors.primaryGradient,
              borderRadius: BorderRadius.circular(MortgageSize.radiusField),
              boxShadow: widget.loading ? null : MortgageShadows.button,
            ),
            child: widget.loading
                ? const SizedBox(
                    width: 20,
                    height: 20,
                    child: CircularProgressIndicator(
                      strokeWidth: 2,
                      valueColor: AlwaysStoppedAnimation<Color>(Colors.white),
                    ),
                  )
                : Row(
                    mainAxisSize: MainAxisSize.min,
                    children: <Widget>[
                      const Icon(
                        Icons.calculate_outlined,
                        size: 19,
                        color: Colors.white,
                      ),
                      const SizedBox(width: 8),
                      Text(
                        widget.label,
                        style: const TextStyle(
                          fontSize: 16,
                          fontWeight: FontWeight.w600,
                          letterSpacing: 0.4,
                          color: Colors.white,
                        ),
                      ),
                    ],
                  ),
          ),
        ),
      ),
    );
  }
}
