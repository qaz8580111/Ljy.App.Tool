import 'package:flutter/foundation.dart';

/// 直播源类型：决定播放内核能否直接播放，以及列表中的排序权重。
enum LiveStreamKind { hls, flv, mp4, iframe, page, unknown }

/// 一条候选直播源（线路）。
///
/// [url] 同时作为唯一标识；[referer] 为嗅探/解析出该地址的页面，
/// 播放时作为 Referer 请求头携带，用于通过来源站点的防盗链校验。
@immutable
class LiveStream {
  const LiveStream({
    required this.url,
    required this.kind,
    this.label = '',
    this.quality = '',
    this.referer = '',
    this.origin = '',
    this.headers = const <String, String>{},
    this.alive,
  });

  final String url;
  final LiveStreamKind kind;
  final String label;
  final String quality;
  final String referer;

  /// 发现来源：adapter / sniffer / manual。
  final String origin;
  final Map<String, String> headers;

  /// 探活结果：null 表示尚未探测。
  final bool? alive;

  String get id => url;

  bool get playable =>
      kind == LiveStreamKind.hls ||
      kind == LiveStreamKind.flv ||
      kind == LiveStreamKind.mp4;

  String get host => Uri.tryParse(url)?.host ?? '';

  String get kindLabel => switch (kind) {
    LiveStreamKind.hls => 'HLS',
    LiveStreamKind.flv => 'FLV',
    LiveStreamKind.mp4 => 'MP4',
    LiveStreamKind.iframe => '内嵌',
    LiveStreamKind.page => '网页',
    LiveStreamKind.unknown => '未知',
  };

  String get displayLabel {
    if (label.trim().isNotEmpty) return label.trim();
    return host.isEmpty ? kindLabel : '$kindLabel · $host';
  }

  LiveStream copyWith({
    String? label,
    String? quality,
    String? referer,
    String? origin,
    Map<String, String>? headers,
    bool? alive,
    bool clearAlive = false,
  }) {
    return LiveStream(
      url: url,
      kind: kind,
      label: label ?? this.label,
      quality: quality ?? this.quality,
      referer: referer ?? this.referer,
      origin: origin ?? this.origin,
      headers: headers ?? this.headers,
      alive: clearAlive ? null : (alive ?? this.alive),
    );
  }

  Map<String, dynamic> toJson() => <String, dynamic>{
    'url': url,
    'kind': kind.name,
    'label': label,
    'quality': quality,
    'referer': referer,
    'origin': origin,
    'headers': headers,
    'alive': alive,
  };

  factory LiveStream.fromJson(Map<String, dynamic> json) {
    final String rawKind = json['kind']?.toString() ?? '';
    return LiveStream(
      url: json['url']?.toString() ?? '',
      kind: LiveStreamKind.values.firstWhere(
        (LiveStreamKind item) => item.name == rawKind,
        orElse: () => LiveStreamKind.unknown,
      ),
      label: json['label']?.toString() ?? '',
      quality: json['quality']?.toString() ?? '',
      referer: json['referer']?.toString() ?? '',
      origin: json['origin']?.toString() ?? '',
      headers: _stringMap(json['headers']),
      alive: json['alive'] is bool ? json['alive'] as bool : null,
    );
  }

  static Map<String, String> _stringMap(Object? raw) {
    if (raw is! Map) return const <String, String>{};
    return raw.map(
      (Object? key, Object? value) =>
          MapEntry<String, String>(key.toString(), value.toString()),
    );
  }
}
