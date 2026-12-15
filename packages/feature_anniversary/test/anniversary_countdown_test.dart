import 'package:feature_anniversary/src/domain/anniversary_countdown.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  group('anniversaryDaysTogether', () {
    test('起始日当天为 0 天', () {
      expect(
        anniversaryDaysTogether(
          now: DateTime(2019, 11, 25, 23, 59),
          start: DateTime(2019, 11, 25),
        ),
        0,
      );
    });

    test('跨天后按自然日计算，忽略时分秒', () {
      expect(
        anniversaryDaysTogether(
          now: DateTime(2020, 1, 1, 0, 0, 1),
          start: DateTime(2019, 11, 25, 18, 30),
        ),
        37,
      );
    });
  });

  group('anniversaryCountdown', () {
    test('今年未到：按天/时/分/秒分解', () {
      final AnniversaryCountdown countdown = anniversaryCountdown(
        10,
        12,
        now: DateTime(2026, 10, 10, 8, 30, 15),
      );
      expect(countdown.isToday, isFalse);
      expect(countdown.days, 1);
      expect(countdown.hours, 15);
      expect(countdown.minutes, 29);
      expect(countdown.seconds, 45);
      expect(countdown.text, '1天15时29分45秒');
      expect(countdown.clock, '15:29:45');
    });

    test('今年已过：顺延到明年', () {
      final AnniversaryCountdown countdown = anniversaryCountdown(
        2,
        14,
        now: DateTime(2026, 3, 1),
      );
      expect(countdown.isToday, isFalse);
      expect(countdown.days, 350);
    });

    test('当天：年-月-日全等才算当天', () {
      expect(
        anniversaryCountdown(2, 14, now: DateTime(2026, 2, 14, 9)).isToday,
        isTrue,
      );
      // 原版只比较「日」，同月不同日会误判；这里必须是 false。
      expect(
        anniversaryCountdown(2, 15, now: DateTime(2026, 3, 15, 9)).isToday,
        isFalse,
      );
    });
  });
}
