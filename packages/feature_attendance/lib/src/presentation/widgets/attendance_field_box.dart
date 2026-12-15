import 'package:material_ui/material_ui.dart';

import '../../utils/attendance_date_utils.dart';

const Color _labelColor = Color(0xFF9AA0A6);
const Color _valueColor = Color(0xFF1F2329);
const Color _borderColor = Color(0xFFE5E7EB);

/// 统一的查询控件外观：44dp 高、8dp 圆角、白底描边。
class AttendanceFieldShell extends StatelessWidget {
  const AttendanceFieldShell({
    super.key,
    required this.child,
    this.onTap,
    this.enabled = true,
  });

  final Widget child;
  final VoidCallback? onTap;
  final bool enabled;

  @override
  Widget build(BuildContext context) {
    final Widget box = Container(
      height: 44,
      padding: const EdgeInsets.symmetric(horizontal: 12),
      decoration: BoxDecoration(
        color: enabled ? Colors.white : const Color(0xFFF7F8FA),
        borderRadius: BorderRadius.circular(8),
        border: Border.all(color: _borderColor),
      ),
      child: child,
    );
    if (onTap == null || !enabled) return box;
    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTap: onTap,
      child: box,
    );
  }
}

/// 日期选择框：点击唤起系统日期选择器。
class AttendanceDateField extends StatelessWidget {
  const AttendanceDateField({
    super.key,
    required this.label,
    required this.value,
    required this.onChanged,
    this.firstDate,
    this.lastDate,
  });

  final String label;
  final DateTime value;
  final ValueChanged<DateTime> onChanged;

  /// 可选的下限日期，默认两年前的 1 月 1 日。
  final DateTime? firstDate;

  /// 可选的上限日期，默认今天。
  ///
  /// 查询区间的截止日期需要允许选择未来日期，可显式传入远期上限。
  final DateTime? lastDate;

  Future<void> _pick(BuildContext context) async {
    final DateTime now = DateTime.now();
    final DateTime first = firstDate ?? DateTime(now.year - 2, 1, 1);
    final DateTime last = lastDate ?? now;
    DateTime initial = value.isAfter(last) ? last : value;
    if (initial.isBefore(first)) initial = first;
    final DateTime? picked = await showDatePicker(
      context: context,
      initialDate: initial,
      firstDate: first,
      lastDate: last,
    );
    if (picked != null) onChanged(picked);
  }

  @override
  Widget build(BuildContext context) {
    return AttendanceFieldShell(
      onTap: () => _pick(context),
      child: Row(
        children: <Widget>[
          Text(label, style: const TextStyle(fontSize: 12, color: _labelColor)),
          const SizedBox(width: 6),
          Expanded(
            child: Text(
              attendanceFormatDate(value),
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: const TextStyle(fontSize: 14, color: _valueColor),
            ),
          ),
          const Icon(Icons.calendar_today_outlined, size: 14, color: _labelColor),
        ],
      ),
    );
  }
}

/// 下拉选择框：外观与日期框保持一致。
class AttendanceDropdownField<T> extends StatelessWidget {
  const AttendanceDropdownField({
    super.key,
    required this.label,
    required this.value,
    required this.items,
    required this.onChanged,
    this.enabled = true,
    this.hint,
  });

  final String label;
  final T? value;
  final List<DropdownMenuItem<T>> items;
  final ValueChanged<T?>? onChanged;
  final bool enabled;
  final String? hint;

  @override
  Widget build(BuildContext context) {
    return AttendanceFieldShell(
      enabled: enabled,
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
                icon: const Icon(
                  Icons.expand_more,
                  size: 18,
                  color: _labelColor,
                ),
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
