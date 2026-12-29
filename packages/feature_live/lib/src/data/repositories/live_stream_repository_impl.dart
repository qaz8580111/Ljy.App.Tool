import '../../domain/entities/live_match.dart';
import '../../domain/entities/live_stream.dart';
import '../../domain/repositories/live_site_repository.dart';
import '../../domain/repositories/live_stream_repository.dart';
import '../../domain/services/match_scraper.dart';
import '../../utils/live_error.dart';
import '../../utils/stream_url_utils.dart';
import '../scraper/adapter_registry.dart';
import '../scraper/stream_prober.dart';

/// 编排层：把站点适配器 / 通用抓取 / 探活 / 本地记忆组合成页面可直接消费的结果。
class LiveStreamRepositoryImpl implements LiveStreamRepository {
  LiveStreamRepositoryImpl({
    required this._adapters,
    required MatchScraper fallbackScraper,
    required this._prober,
    required this._siteRepository,
  }) : _fallback = fallbackScraper;

  final AdapterRegistry _adapters;
  final MatchScraper _fallback;
  final StreamProber _prober;
  final LiveSiteRepository _siteRepository;

  @override
  Future<List<LiveMatch>> fetchMatches(Uri siteUri) {
    final MatchScraper scraper = _adapters.resolve(siteUri) ?? _fallback;
    return scraper.fetchMatches(siteUri);
  }

  @override
  Future<List<LiveStream>> fetchStreams(LiveMatch match) async {
    final Uri? detailUri = Uri.tryParse(match.detailUrl);
    if (detailUri == null) {
      throw const LiveException('场次地址无效，请返回重新选择');
    }
    final MatchScraper scraper = _adapters.resolve(detailUri) ?? _fallback;
    final List<LiveStream> raw = await scraper.fetchStreams(match);
    return mergeStreams(raw, matchKey: match.key);
  }

  @override
  Future<List<LiveStream>> mergeStreams(
    Iterable<LiveStream> incoming, {
    Iterable<LiveStream> existing = const <LiveStream>[],
    String matchKey = '',
  }) async {
    // 1. 归一化去重：同一地址优先保留带 Referer 与更完整标签的版本。
    final Map<String, LiveStream> merged = <String, LiveStream>{};
    for (final LiveStream stream in <LiveStream>[...existing, ...incoming]) {
      if (stream.url.isEmpty) continue;
      final String key = dedupeKey(stream.url);
      final LiveStream? current = merged[key];
      if (current == null) {
        merged[key] = stream;
      } else if (current.referer.isEmpty && stream.referer.isNotEmpty) {
        merged[key] = stream.copyWith(
          label: current.label.isEmpty ? stream.label : current.label,
          alive: current.alive ?? stream.alive,
        );
      }
    }
    List<LiveStream> list = merged.values.toList();

    // 2. 仅对尚未探测的直链并发探活，已有结果不重复请求。
    final List<LiveStream> pending = list
        .where((LiveStream item) => item.playable && item.alive == null)
        .toList(growable: false);
    if (pending.isNotEmpty) {
      final List<LiveStream> probed = await _prober.probeAll(pending);
      final Map<String, bool?> aliveByKey = <String, bool?>{
        for (final LiveStream item in probed) dedupeKey(item.url): item.alive,
      };
      list = list
          .map((LiveStream item) {
            if (!item.playable || item.alive != null) return item;
            final String key = dedupeKey(item.url);
            if (!aliveByKey.containsKey(key)) return item;
            return item.copyWith(alive: aliveByKey[key]);
          })
          .toList(growable: false);
    }

    // 3. 排序：上次可用 > 存活 > 类型（HLS 优先）。
    final String? lastGood = matchKey.isEmpty
        ? null
        : await _siteRepository.lastGoodUrl(matchKey);
    list.sort((LiveStream a, LiveStream b) => _compare(a, b, lastGood));
    return list;
  }

  int _compare(LiveStream a, LiveStream b, String? lastGood) {
    final String? goodKey = lastGood == null || lastGood.isEmpty
        ? null
        : dedupeKey(lastGood);
    final bool aGood = goodKey != null && dedupeKey(a.url) == goodKey;
    final bool bGood = goodKey != null && dedupeKey(b.url) == goodKey;
    if (aGood != bGood) return aGood ? -1 : 1;

    final int deadA = a.alive == false ? 1 : 0;
    final int deadB = b.alive == false ? 1 : 0;
    if (deadA != deadB) return deadA.compareTo(deadB);

    final int kindOrder = streamKindRank(a.kind).compareTo(
      streamKindRank(b.kind),
    );
    if (kindOrder != 0) return kindOrder;
    return a.url.compareTo(b.url);
  }
}
