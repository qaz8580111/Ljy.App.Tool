import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import '../../utils/mortgage_theme.dart';

/// 输入框：标签在上、数值居中偏左、单位在右；聚焦时描边 + 白底 + 投影。
class MortgageField extends StatefulWidget {
  const MortgageField({
    super.key,
    required this.label,
    required this.hint,
    required this.unit,
    required this.controller,
    this.keyboardType = TextInputType.number,
    this.formatter,
    this.textInputAction = TextInputAction.next,
    this.onSubmitted,
  });

  final String label;
  final String hint;
  final String unit;
  final TextEditingController controller;
  final TextInputType keyboardType;
  final TextInputFormatter? formatter;
  final TextInputAction textInputAction;
  final ValueChanged<String>? onSubmitted;

  @override
  State<MortgageField> createState() => _MortgageFieldState();
}

class _MortgageFieldState extends State<MortgageField> {
  late final FocusNode _focus;

  @override
  void initState() {
    super.initState();
    _focus = FocusNode()..addListener(_onFocusChanged);
  }

  @override
  void dispose() {
    _focus
      ..removeListener(_onFocusChanged)
      ..dispose();
    super.dispose();
  }

  void _onFocusChanged() {
    if (mounted) setState(() {});
  }

  @override
  Widget build(BuildContext context) {
    final bool focused = _focus.hasFocus;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: <Widget>[
        Row(
          children: <Widget>[
            Text(
              widget.label,
              style: const TextStyle(
                fontSize: 13,
                fontWeight: FontWeight.w500,
                color: MortgageColors.textSub,
              ),
            ),
            const SizedBox(width: 4),
            const Text(
              '必填',
              style: TextStyle(fontSize: 11, color: MortgageColors.textHint),
            ),
          ],
        ),
        const SizedBox(height: MortgageSpace.gapS),
        AnimatedContainer(
          duration: const Duration(milliseconds: 180),
          curve: Curves.easeOut,
          height: MortgageSize.fieldH,
          padding: const EdgeInsets.symmetric(horizontal: 14),
          decoration: BoxDecoration(
            color: focused ? MortgageColors.card : MortgageColors.fieldBg,
            borderRadius: BorderRadius.circular(MortgageSize.radiusField),
            border: Border.all(
              width: focused ? 1.4 : 1,
              color: focused ? MortgageColors.primary : MortgageColors.divider,
            ),
            boxShadow: focused ? MortgageShadows.field : null,
          ),
          child: Row(
            children: <Widget>[
              Expanded(
                child: TextField(
                  controller: widget.controller,
                  focusNode: _focus,
                  keyboardType: widget.keyboardType,
                  textInputAction: widget.textInputAction,
                  inputFormatters: widget.formatter == null
                      ? null
                      : <TextInputFormatter>[widget.formatter!],
                  onSubmitted: widget.onSubmitted,
                  cursorColor: MortgageColors.primary,
                  style: const TextStyle(
                    fontSize: 17,
                    fontWeight: FontWeight.w600,
                    color: MortgageColors.textMain,
                    fontFeatures: <FontFeature>[FontFeature.tabularFigures()],
                  ),
                  decoration: InputDecoration.collapsed(
                    hintText: widget.hint,
                    hintStyle: const TextStyle(
                      fontSize: 15,
                      fontWeight: FontWeight.w400,
                      color: MortgageColors.textHint,
                    ),
                  ),
                ),
              ),
              const SizedBox(width: 8),
              Text(
                widget.unit,
                style: TextStyle(
                  fontSize: 13,
                  fontWeight: FontWeight.w500,
                  color: focused
                      ? MortgageColors.primary
                      : MortgageColors.textHint,
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }
}
