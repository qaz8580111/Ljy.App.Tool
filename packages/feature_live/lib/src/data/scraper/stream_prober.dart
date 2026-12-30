import 'package:http/http.dart' as http;

import '../../domain/entities/live_stream.dart';
import '../network/live_fetcher.dart';

/// 线路探活：并发发 Range 请求，3 秒内拿到 2xx/3xx 响应头视为可用。
/// 只读响应头即断开，避免 FLV 等长连接直播流等完整响应体而误判失效。
class StreamProber {
  StreamProber({
    LiveFetcher? fetcher,
    this._clientFactory,
    this.timeout = const Duration(seconds: 3),
    this.concurrency = 4,
  }) : _injectedFetcher = fetcher;

  final LiveFetcher? _injectedFetcher;
  final http.Client Function()? _clientFactory;
  final Duration timeout;
  final int concurrency;

  late final LiveFetcher _http =
      _injectedFetcher ??
      LiveFetcher(clientFactory: _clientFactory, timeout: timeout);

  Future<bool> probe(LiveStream stream) async {
    // 非直链（内嵌页 / 播放页）不做探测，保留展示由用户决定是否继续嗅探。
    if (!stream.playable) return true;
    final Uri? uri = Uri.tryParse(stream.url);
    if (uri == null) return false;
    try {
      final int statusCode = await _http.probeStatus(
        uri,
        headers: <String, String>{...stream.headers, 'Range': 'bytes=0-1'},
        referer: stream.referer,
        timeout: timeout,
      );
      return statusCode >= 200 && statusCode < 400;
    } on Object {
      return false;
    }
  }

  Future<List<LiveStream>> probeAll(List<LiveStream> streams) async {
    if (streams.isEmpty) return const <LiveStream>[];
    final List<LiveStream> result = List<LiveStream>.of(streams);
    int cursor = 0;
    Future<void> worker() async {
      while (cursor < streams.length) {
        final int index = cursor;
        cursor++;
        final bool alive = await probe(streams[index]);
        result[index] = streams[index].copyWith(alive: alive);
      }
    }

    final int workers = concurrency.clamp(1, streams.length);
    await Future.wait(
      List<Future<void>>.generate(workers, (_) => worker()),
    );
    return result;
  }
}
