import 'package:flutter/foundation.dart';

/// 直播源下拉选项：来自后台系统字典（category=LIVE、key=SOURCE_URL）。
@immutable
class LiveSourceOption {
  const LiveSourceOption({required this.label, required this.url});

  final String label;
  final String url;

  String get host => Uri.tryParse(url)?.host ?? url;
}
