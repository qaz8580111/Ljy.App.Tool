import 'package:flutter/foundation.dart';

/// 一场可观看的比赛（场次）。
@immutable
class LiveMatch {
  const LiveMatch({
    required this.id,
    required this.title,
    required this.detailUrl,
    this.league = '',
    this.startTimeText = '',
    this.statusText = '',
    this.origin = '',
  });

  final String id;
  final String title;

  /// 场次详情页，嗅探与线路解析都以它为入口。
  final String detailUrl;
  final String league;
  final String startTimeText;
  final String statusText;
  final String origin;

  /// 记忆上次可用线路时使用的键。
  String get key => detailUrl.isNotEmpty ? detailUrl : id;

  String get host => Uri.tryParse(detailUrl)?.host ?? '';

  Map<String, dynamic> toJson() => <String, dynamic>{
    'id': id,
    'title': title,
    'detailUrl': detailUrl,
    'league': league,
    'startTimeText': startTimeText,
    'statusText': statusText,
    'origin': origin,
  };

  factory LiveMatch.fromJson(Map<String, dynamic> json) => LiveMatch(
    id: json['id']?.toString() ?? '',
    title: json['title']?.toString() ?? '',
    detailUrl: json['detailUrl']?.toString() ?? '',
    league: json['league']?.toString() ?? '',
    startTimeText: json['startTimeText']?.toString() ?? '',
    statusText: json['statusText']?.toString() ?? '',
    origin: json['origin']?.toString() ?? '',
  );
}
