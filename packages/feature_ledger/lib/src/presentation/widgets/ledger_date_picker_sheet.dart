import 'package:cupertino_ui/cupertino_ui.dart';
import 'package:material_ui/material_ui.dart';

import '../../utils/ledger_theme.dart';

/// 中文滚轮日期选择（2000-01-01 ~ 2030-12-31）。
///
/// 系统 `showDatePicker` 依赖 Material 本地化配置，这里用 Cupertino 滚轮实现，
/// 既保证中文展示，也与 iOS 交互习惯一致。
Future<DateTime?> showLedgerDatePicker(
  BuildContext context, {
  DateTime? initial,
}) {
  return showModalBottomSheet<DateTime>(
    context: context,
    backgroundColor: Colors.transparent,
    barrierColor: LedgerColors.mask,
    builder: (BuildContext context) => _LedgerDatePickerSheet(initial: initial),
  );
}

class _LedgerDatePickerSheet extends StatefulWidget {
  const _LedgerDatePickerSheet({this.initial});

  final DateTime? initial;

  @override
  State<_LedgerDatePickerSheet> createState() => _LedgerDatePickerSheetState();
}

class _LedgerDatePickerSheetState extends State<_LedgerDatePickerSheet> {
  static const int _minYear = 2000;
  static const int _maxYear = 2030;

  late int _year;
  late int _month;
  late int _day;

  late final FixedExtentScrollController _yearController;
  late final FixedExtentScrollController _monthController;
  late final FixedExtentScrollController _dayController;

  @override
  void initState() {
    super.initState();
    final DateTime initial = widget.initial ?? DateTime.now();
    _year = initial.year.clamp(_minYear, _maxYear);
    _month = initial.month;
    _day = initial.day.clamp(1, _daysOf(_year, _month));
    _yearController = FixedExtentScrollController(
      initialItem: _year - _minYear,
    );
    _monthController = FixedExtentScrollController(initialItem: _month - 1);
    _dayController = FixedExtentScrollController(initialItem: _day - 1);
  }

  @override
  void dispose() {
    _yearController.dispose();
    _monthController.dispose();
    _dayController.dispose();
    super.dispose();
  }

  int _daysOf(int year, int month) => DateTime(year, month + 1, 0).day;

  /// 年份 / 月份变化后修正天数，避免出现 2 月 31 日。
  void _clampDay() {
    final int maxDay = _daysOf(_year, _month);
    if (_day <= maxDay) return;
    _day = maxDay;
    _dayController.jumpToItem(_day - 1);
  }

  @override
  Widget build(BuildContext context) {
    return Container(
      decoration: const BoxDecoration(
        color: LedgerColors.card,
        borderRadius: BorderRadius.vertical(top: Radius.circular(10)),
      ),
      child: SafeArea(
        top: false,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: <Widget>[
            SizedBox(
              height: 44,
              child: Row(
                children: <Widget>[
                  TextButton(
                    onPressed: () => Navigator.of(context).pop(),
                    child: const Text(
                      '取消',
                      style: TextStyle(
                        fontSize: 15,
                        color: LedgerColors.textSecondary,
                      ),
                    ),
                  ),
                  const Expanded(
                    child: Text(
                      '选择日期',
                      textAlign: TextAlign.center,
                      style: TextStyle(
                        fontSize: 16,
                        fontWeight: FontWeight.w500,
                        color: LedgerColors.textPrimary,
                      ),
                    ),
                  ),
                  TextButton(
                    onPressed: () =>
                        Navigator.of(context)
                            .pop(DateTime(_year, _month, _day)),
                    child: const Text(
                      '确定',
                      style: TextStyle(
                        fontSize: 15,
                        fontWeight: FontWeight.w500,
                        color: LedgerColors.primary,
                      ),
                    ),
                  ),
                ],
              ),
            ),
            const Divider(height: 0.5, color: LedgerColors.divider),
            SizedBox(
              height: 200,
              child: Row(
                children: <Widget>[
                  Expanded(
                    flex: 3,
                    child: CupertinoPicker(
                      itemExtent: 36,
                      scrollController: _yearController,
                      onSelectedItemChanged: (int index) {
                        setState(() {
                          _year = _minYear + index;
                          _clampDay();
                        });
                      },
                      children: <Widget>[
                        for (int year = _minYear; year <= _maxYear; year++)
                          Center(child: Text('$year年', style: _style)),
                      ],
                    ),
                  ),
                  Expanded(
                    flex: 2,
                    child: CupertinoPicker(
                      itemExtent: 36,
                      scrollController: _monthController,
                      onSelectedItemChanged: (int index) {
                        setState(() {
                          _month = index + 1;
                          _clampDay();
                        });
                      },
                      children: <Widget>[
                        for (int month = 1; month <= 12; month++)
                          Center(child: Text('$month月', style: _style)),
                      ],
                    ),
                  ),
                  Expanded(
                    flex: 2,
                    child: CupertinoPicker(
                      itemExtent: 36,
                      scrollController: _dayController,
                      onSelectedItemChanged: (int index) {
                        setState(() => _day = index + 1);
                      },
                      children: <Widget>[
                        for (int day = 1; day <= _daysOf(_year, _month); day++)
                          Center(child: Text('$day日', style: _style)),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  static const TextStyle _style = TextStyle(
    fontSize: 16,
    color: LedgerColors.textPrimary,
  );
}
