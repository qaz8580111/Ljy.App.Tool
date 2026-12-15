import 'package:material_ui/material_ui.dart';

import '../../data/models/blog_models.dart';

const Color _labelColor = Color(0xFF9AA0A6);
const Color _valueColor = Color(0xFF1F2329);
const Color _borderColor = Color(0xFFE5E7EB);

/// 统一的输入控件外观：白底、圆角、细描边。
class BlogFieldShell extends StatelessWidget {
  const BlogFieldShell({
    super.key,
    required this.child,
    this.height = 46,
  });

  final Widget child;
  final double height;

  @override
  Widget build(BuildContext context) {
    return Container(
      height: height,
      padding: const EdgeInsets.symmetric(horizontal: 12),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(10),
        border: Border.all(color: _borderColor),
      ),
      child: child,
    );
  }
}

/// 带标题的表单块：标题在上，控件在下。
class BlogLabeledField extends StatelessWidget {
  const BlogLabeledField({
    super.key,
    required this.label,
    required this.child,
    this.required = false,
  });

  final String label;
  final Widget child;
  final bool required;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: <Widget>[
        Padding(
          padding: const EdgeInsets.only(bottom: 8),
          child: Text.rich(
            TextSpan(
              text: label,
              style: const TextStyle(
                fontSize: 13,
                fontWeight: FontWeight.w600,
                color: Color(0xFF5A5A60),
              ),
              children: required
                  ? const <InlineSpan>[
                      TextSpan(
                        text: ' *',
                        style: TextStyle(color: Color(0xFFE5484D)),
                      ),
                    ]
                  : null,
            ),
          ),
        ),
        child,
      ],
    );
  }
}

/// 下拉选择框：与考勤模块保持一致的交互外观。
class BlogDropdownField<T> extends StatelessWidget {
  const BlogDropdownField({
    super.key,
    required this.label,
    required this.value,
    required this.items,
    required this.onChanged,
    this.hint,
    this.enabled = true,
  });

  final String label;
  final T? value;
  final List<DropdownMenuItem<T>> items;
  final ValueChanged<T?>? onChanged;
  final String? hint;
  final bool enabled;

  @override
  Widget build(BuildContext context) {
    return BlogFieldShell(
      child: Row(
        children: <Widget>[
          Text(label, style: const TextStyle(fontSize: 12, color: _labelColor)),
          const SizedBox(width: 6),
          Expanded(
            child: DropdownButtonHideUnderline(
              child: DropdownButton<T>(
                value: value,
                items: items,
                onChanged: enabled ? onChanged : null,
                isExpanded: true,
                isDense: true,
                icon: const Icon(Icons.expand_more, size: 18, color: _labelColor),
                style: TextStyle(
                  fontSize: 14,
                  color: enabled ? _valueColor : _labelColor,
                ),
                hint: hint == null
                    ? null
                    : Text(
                        hint!,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(fontSize: 14, color: _labelColor),
                      ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

/// 统一的文本框装饰。
InputDecoration blogInputDecoration(String hint, {int? maxLength}) {
  return InputDecoration(
    hintText: hint,
    hintStyle: const TextStyle(fontSize: 14, color: _labelColor),
    filled: true,
    fillColor: Colors.white,
    isDense: true,
    counterText: maxLength == null ? null : '',
    contentPadding: const EdgeInsets.symmetric(horizontal: 12, vertical: 13),
    border: OutlineInputBorder(
      borderRadius: BorderRadius.circular(10),
      borderSide: const BorderSide(color: _borderColor),
    ),
    enabledBorder: OutlineInputBorder(
      borderRadius: BorderRadius.circular(10),
      borderSide: const BorderSide(color: _borderColor),
    ),
    focusedBorder: OutlineInputBorder(
      borderRadius: BorderRadius.circular(10),
      borderSide: const BorderSide(color: Color(0xFF2F6BFF)),
    ),
  );
}

/// 标签多选：用筛选胶囊承载，避免多选下拉的交互成本。
class BlogTagSelector extends StatelessWidget {
  const BlogTagSelector({
    super.key,
    required this.options,
    required this.selected,
    required this.onChanged,
  });

  final List<BlogTypeOption> options;
  final Set<int> selected;
  final ValueChanged<Set<int>> onChanged;

  @override
  Widget build(BuildContext context) {
    if (options.isEmpty) {
      return const Text(
        '暂无可选标签',
        style: TextStyle(fontSize: 13, color: _labelColor),
      );
    }
    return Wrap(
      spacing: 8,
      runSpacing: 8,
      children: <Widget>[
        for (final BlogTypeOption option in options)
          FilterChip(
            label: Text(option.name),
            selected: selected.contains(option.id),
            onSelected: (bool value) {
              final Set<int> next = Set<int>.of(selected);
              if (value) {
                next.add(option.id);
              } else {
                next.remove(option.id);
              }
              onChanged(next);
            },
          ),
      ],
    );
  }
}
