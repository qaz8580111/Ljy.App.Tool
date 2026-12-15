import '../data/anniversary_config.dart';

/// 倒数日结果。当天时 [isToday] 为 `true`，调用方改用当天文案。
class AnniversaryCountdown {
  const AnniversaryCountdown({
    required this.isToday,
    this.days = 0,
    this.hours = 0,
    this.minutes = 0,
    this.seconds = 0,
  });

  final bool isToday;
  final int days;
  final int hours;
  final int minutes;
  final int seconds;

  /// 文档约定格式：`12天03时04分05秒`。
  String get text => '$days天${_p2(hours)}时${_p2(minutes)}分${_p2(seconds)}秒';

  /// 秒级时间部分：`03:04:05`，用于分块展示。
  String get clock => '${_p2(hours)}:${_p2(minutes)}:${_p2(seconds)}';

  bool sameAs(AnniversaryCountdown other) =>
      isToday == other.isToday &&
      days == other.days &&
      hours == other.hours &&
      minutes == other.minutes &&
      seconds == other.seconds;

  static String _p2(int value) => value.toString().padLeft(2, '0');
}

/// 纪念日页一次性快照：天数 + 两个倒数。
class AnniversarySnapshot {
  const AnniversarySnapshot({
    required this.days,
    required this.birthday,
    required this.love,
  });

  final int days;
  final AnniversaryCountdown birthday;
  final AnniversaryCountdown love;

  bool sameAs(AnniversarySnapshot other) =>
      days == other.days &&
      birthday.sameAs(other.birthday) &&
      love.sameAs(other.love);
}

/// 在一起天数：两端都归零到当日 00:00，起始日当天为 `0`。
int anniversaryDaysTogether({DateTime? now, DateTime? start}) {
  final DateTime current = now ?? DateTime.now();
  final DateTime startDate = start ?? AnniversaryConfig.startDate;
  final DateTime today = DateTime(current.year, current.month, current.day);
  final DateTime first = DateTime(
    startDate.year,
    startDate.month,
    startDate.day,
  );
  return today.difference(first).inDays;
}

/// 倒数日计算：今年已过则顺延到明年；当天用「年-月-日」全等判断，
/// 修复原版只比较「日」导致每月误判的缺陷。
AnniversaryCountdown anniversaryCountdown(int month, int day, {DateTime? now}) {
  final DateTime current = now ?? DateTime.now();
  DateTime target = DateTime(current.year, month, day);

  if (!target.isAfter(current)) {
    final bool isSameDay =
        target.year == current.year &&
        target.month == current.month &&
        target.day == current.day;
    if (isSameDay) {
      return const AnniversaryCountdown(isToday: true);
    }
    target = DateTime(current.year + 1, month, day);
  }

  final Duration diff = target.difference(current);
  return AnniversaryCountdown(
    isToday: false,
    days: diff.inDays,
    hours: diff.inHours % 24,
    minutes: diff.inMinutes % 60,
    seconds: diff.inSeconds % 60,
  );
}

/// 生成当前时刻的完整快照。
AnniversarySnapshot anniversarySnapshotOf({DateTime? now}) {
  final DateTime current = now ?? DateTime.now();
  return AnniversarySnapshot(
    days: anniversaryDaysTogether(now: current),
    birthday: anniversaryCountdown(
      AnniversaryConfig.birthdayMonth,
      AnniversaryConfig.birthdayDay,
      now: current,
    ),
    love: anniversaryCountdown(
      AnniversaryConfig.loveMonth,
      AnniversaryConfig.loveDay,
      now: current,
    ),
  );
}
