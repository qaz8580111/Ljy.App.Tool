import '../entities/live_source_option.dart';

/// 直播源选项仓储：负责从后台字典读取可用的直播源列表。
abstract interface class LiveSourceOptionsRepository {
  Future<List<LiveSourceOption>> loadOptions();
}
