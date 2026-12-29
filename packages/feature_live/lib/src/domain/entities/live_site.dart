import 'package:flutter/foundation.dart';

/// 用户输入过的聚合站地址（仅本地保存，不内置任何站点）。
@immutable
class LiveSite {
  const LiveSite({required this.url, this.name = ''});

  final String url;
  final String name;

  String get host => Uri.tryParse(url)?.host ?? url;

  Map<String, dynamic> toJson() => <String, dynamic>{
    'url': url,
    'name': name,
  };

  factory LiveSite.fromJson(Map<String, dynamic> json) => LiveSite(
    url: json['url']?.toString() ?? '',
    name: json['name']?.toString() ?? '',
  );
}
