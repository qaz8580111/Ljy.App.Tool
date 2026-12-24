import 'package:flutter/foundation.dart';

/// 距下一轮调价窗口的剩余时间快照（按分钟取整）。
///
/// 倒计时完全由端侧基于 `NextWindowDeadline - 当前时间` 计算，不依赖接口返回值。
@immutable
class OilCountdown {
  const OilCountdown({
    required this.days,
    required this.hours,
    required this.minutes,
    required this.expired,
  });

  /// 以 [target] 为调价截止时间，[now] 为当前时间计算剩余天 / 时 / 分。
  factory OilCountdown.fromTarget(DateTime target, DateTime now) {
    final Duration remaining = target.difference(now);
    if (remaining <= Duration.zero) {
      return const OilCountdown(
        days: 0,
        hours: 0,
        minutes: 0,
        expired: true,
      );
    }
    // 向下取整到分钟，避免显示「还剩 0 秒」时数字提前跳变。
    final int totalMinutes = remaining.inMinutes;
    return OilCountdown(
      days: totalMinutes ~/ (24 * 60),
      hours: (totalMinutes % (24 * 60)) ~/ 60,
      minutes: totalMinutes % 60,
      expired: false,
    );
  }

  final int days;
  final int hours;
  final int minutes;

  /// 是否已到调价窗口。
  final bool expired;

  bool sameAs(OilCountdown? other) {
    if (other == null) return false;
    return days == other.days &&
        hours == other.hours &&
        minutes == other.minutes &&
        expired == other.expired;
  }

  /// 无障碍朗读与测试使用的完整文案。
  String get label => expired ? '调价窗口已到' : '$days 天 $hours 小时 $minutes 分';
}
