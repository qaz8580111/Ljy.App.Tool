import '../domain/entities/live_stream.dart';

/// 统一 UA：聚合站与流地址多按移动端 Safari 下发，避免被引导去下载 App。
const String kLiveUserAgent =
    'Mozilla/5.0 (iPhone; CPU iPhone OS 17_0 like Mac OS X) '
    'AppleWebKit/605.1.15 (KHTML, like Gecko) Version/17.0 Mobile/15E148 Safari/604.1';

/// 桌面端 UA：部分第三方播放页对移动 UA 只展示聊天室，需桌面 UA 才下发比赛播放器。
const String kLiveDesktopUserAgent =
    'Mozilla/5.0 (Windows NT 10.0; Win64; x64) AppleWebKit/537.36 '
    '(KHTML, like Gecko) Chrome/131.0.0.0 Safari/537.36';

/// 站点是否需要桌面 UA：jytv01 移动 UA 会被重定向到不可达的 m 站，
/// hxrvy 对移动 UA 只渲染聊天室，不下发播放器 iframe。
bool needsDesktopUserAgent(String host) {
  final String lower = host.toLowerCase();
  return _matchesDomain(lower, 'jytv01.com') ||
      _matchesDomain(lower, 'hxrvy.com');
}

bool _matchesDomain(String host, String domain) =>
    host == domain || host.endsWith('.$domain');

/// 返回站点应使用的 UA；无需特殊 UA 时返回 null，由调用方沿用默认移动 UA。
String? preferredUserAgentForHost(String host) =>
    needsDesktopUserAgent(host) ? kLiveDesktopUserAgent : null;

/// 匹配 http(s) 媒体地址；同时兼容 JSON / JS 中被转义的 `https:\/\/...`。
final RegExp _mediaPattern = RegExp(
  r'''https?:(?:\\?/){2}[^\s"'<>]+?\.(?:m3u8|flv|mp4)(?:\?[^\s"'<>]*)?''',
  caseSensitive: false,
);

final RegExp _timePattern = RegExp(
  r'(?:\d{1,2}\s*月\s*\d{1,2}\s*日\s*)?\d{1,2}\s*[:：]\s*\d{2}',
);

/// 把用户输入整理成可请求的 URL；缺少协议时默认补 https。
Uri? parseSiteInput(String input) {
  final String trimmed = input.trim();
  if (trimmed.isEmpty) return null;
  final String lower = trimmed.toLowerCase();
  // 显式写了非 http(s) 协议时直接拒绝，避免被误拼成 https://ftp://...
  if (lower.contains('://') &&
      !lower.startsWith('http://') &&
      !lower.startsWith('https://')) {
    return null;
  }
  final String withScheme = trimmed.startsWith('http://') ||
          trimmed.startsWith('https://')
      ? trimmed
      : 'https://$trimmed';
  final Uri? uri = Uri.tryParse(withScheme);
  if (uri == null || uri.host.isEmpty) return null;
  if (uri.scheme != 'http' && uri.scheme != 'https') return null;
  return uri;
}

/// 还原被转义的 URL 文本，并去掉尾部多余的标点。
String unescapeUrlText(String raw) {
  return raw
      .trim()
      .replaceAll(r'\\u002F', '/')
      .replaceAll(r'\u002F', '/')
      .replaceAll(r'\u0026', '&')
      .replaceAll(r'\/', '/')
      .replaceAll('&amp;', '&')
      .replaceAll(RegExp(r'[,;)\]}>]+$'), '');
}

/// 解析绝对地址；相对地址按 [base] 补全，仅接受 http / https。
String? resolveStreamUrl(String raw, {String? base}) {
  final String text = unescapeUrlText(raw);
  if (text.isEmpty) return null;
  Uri? uri = Uri.tryParse(text);
  if (uri == null) return null;
  if (!uri.hasScheme) {
    final Uri? baseUri = base == null ? null : Uri.tryParse(base);
    if (baseUri == null) return null;
    uri = baseUri.resolveUri(uri);
  }
  if (uri.scheme != 'http' && uri.scheme != 'https') return null;
  return uri.toString();
}

/// 从内嵌播放器地址的 query 参数中提取直连媒体（如 url=https%3A%2F%2F...m3u8）。
String? extractEmbeddedMediaUrl(String url) {
  final Uri? uri = Uri.tryParse(url);
  if (uri == null) return null;
  for (final String value in uri.queryParameters.values) {
    final String? resolved = resolveStreamUrl(value);
    if (resolved == null) continue;
    if (detectStreamKind(resolved) != LiveStreamKind.unknown) return resolved;
  }
  return null;
}

/// 根据地址后缀判断直播源类型。
LiveStreamKind detectStreamKind(String url) {
  final String path =
      (Uri.tryParse(url)?.path ?? url).toLowerCase();
  if (path.endsWith('.m3u8')) return LiveStreamKind.hls;
  if (path.endsWith('.flv')) return LiveStreamKind.flv;
  if (path.endsWith('.mp4') || path.endsWith('.m4v')) return LiveStreamKind.mp4;
  return LiveStreamKind.unknown;
}

/// 从任意文本（HTML / JS / JSON）中提取全部媒体地址。
List<String> extractMediaUrls(String text, {String? base}) {
  final Set<String> seen = <String>{};
  final List<String> result = <String>[];
  for (final RegExpMatch match in _mediaPattern.allMatches(text)) {
    final String? url = resolveStreamUrl(match.group(0)!, base: base);
    if (url == null) continue;
    if (detectStreamKind(url) == LiveStreamKind.unknown) continue;
    if (seen.add(dedupeKey(url))) result.add(url);
  }
  return result;
}

/// 去重键：协议与域名小写、去掉 fragment，query 保留（多为鉴权 token）。
String dedupeKey(String url) {
  final Uri? uri = Uri.tryParse(url);
  if (uri == null) return url;
  return uri
      .replace(scheme: uri.scheme.toLowerCase(), host: uri.host.toLowerCase())
      .removeFragment()
      .toString();
}

/// 从地址或上下文里推断清晰度标签。
String detectQuality(String url, {String context = ''}) {
  final String text = '$url $context'.toLowerCase();
  if (text.contains('1080') || text.contains('蓝光') || text.contains('超清')) {
    return '1080P';
  }
  if (text.contains('720') || text.contains('高清')) return '720P';
  if (text.contains('480') || text.contains('标清')) return '480P';
  return '';
}

/// 播放排序权重：HLS 优先，其次 FLV、MP4。
int streamKindRank(LiveStreamKind kind) => switch (kind) {
  LiveStreamKind.hls => 0,
  LiveStreamKind.flv => 1,
  LiveStreamKind.mp4 => 2,
  LiveStreamKind.iframe => 3,
  LiveStreamKind.page => 4,
  LiveStreamKind.unknown => 5,
};

/// 从场次标题中提取开赛时间文本。
String extractTimeText(String text) {
  final RegExpMatch? match = _timePattern.firstMatch(text);
  return match?.group(0)?.replaceAll(RegExp(r'\s+'), '') ?? '';
}
