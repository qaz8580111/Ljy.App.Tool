/// 纪念日业务常量：全部来自原小程序硬编码，本模块不接任何后端接口。
abstract final class AnniversaryConfig {
  /// 在一起起始日（原版 `2019/11/25 00:00:00`）。
  static final DateTime startDate = DateTime(2019, 11, 25);

  /// 起始日展示文案。
  static const String startDateText = '2019.11.25';

  /// 生日（月, 日）。
  static const int birthdayMonth = 10;
  static const int birthdayDay = 12;

  /// 相恋纪念日（月, 日）。
  static const int loveMonth = 2;
  static const int loveDay = 14;

  /// 心动动画中逐字浮现的署名。
  static const String signature = '倪小鱼';

  /// 当天文案（保留原版措辞）。
  static const String birthdayTodayText = '今天是她的生日，笨蛋！！！';
  static const String loveTodayText = '今天是你们在一起的日子，笨蛋！！！';
}
