import 'package:feature_live/src/data/repositories/live_stream_repository_impl.dart';
import 'package:feature_live/src/data/scraper/adapter_registry.dart';
import 'package:feature_live/src/data/scraper/generic_match_scraper.dart';
import 'package:feature_live/src/data/scraper/stream_prober.dart';
import 'package:feature_live/src/domain/entities/live_stream.dart';
import 'package:feature_live/src/domain/services/match_scraper.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';

import 'helpers/fakes.dart';

LiveStream _stream(String url, LiveStreamKind kind) =>
    LiveStream(url: url, kind: kind, label: url, origin: 'test');

void main() {
  test('合并去重、并发探活，并按上次可用与类型排序', () async {
    final MockClient probeClient = MockClient((http.Request request) async {
      if (request.url.host == 'dead.example.com') {
        return http.Response('', 404);
      }
      return http.Response('', 206);
    });
    final FakeSiteRepository siteRepository = FakeSiteRepository()
      ..lastGood['match-1'] = 'https://good.example.com/live.m3u8';
    final LiveStreamRepositoryImpl repository = LiveStreamRepositoryImpl(
      adapters: AdapterRegistry(const <MatchScraper>[]),
      fallbackScraper: GenericMatchScraper(
        clientFactory: () => MockClient((_) async => http.Response('', 200)),
      ),
      prober: StreamProber(clientFactory: () => probeClient),
      siteRepository: siteRepository,
    );

    final List<LiveStream> merged = await repository.mergeStreams(
      <LiveStream>[
        _stream('https://dead.example.com/a.m3u8', LiveStreamKind.hls),
        _stream('https://cdn.example.com/b.flv', LiveStreamKind.flv),
        _stream('https://good.example.com/live.m3u8', LiveStreamKind.hls),
        // 与上一条仅域名大小写不同，应被去重。
        _stream('https://CDN.example.com/b.flv', LiveStreamKind.flv),
      ],
      matchKey: 'match-1',
    );

    expect(merged, hasLength(3));
    expect(merged.map((LiveStream item) => item.url).toList(), <String>[
      'https://good.example.com/live.m3u8',
      'https://cdn.example.com/b.flv',
      'https://dead.example.com/a.m3u8',
    ]);
    expect(merged[0].alive, isTrue);
    expect(merged[1].alive, isTrue);
    expect(merged[2].alive, isFalse);
  });

  test('已有探活结果不重复探测', () async {
    int probes = 0;
    final MockClient probeClient = MockClient((http.Request request) async {
      probes++;
      return http.Response('', 206);
    });
    final LiveStreamRepositoryImpl repository = LiveStreamRepositoryImpl(
      adapters: AdapterRegistry(const <MatchScraper>[]),
      fallbackScraper: GenericMatchScraper(
        clientFactory: () => MockClient((_) async => http.Response('', 200)),
      ),
      prober: StreamProber(clientFactory: () => probeClient),
      siteRepository: FakeSiteRepository(),
    );

    final List<LiveStream> merged = await repository.mergeStreams(
      <LiveStream>[
        _stream('https://cdn.example.com/a.m3u8', LiveStreamKind.hls)
            .copyWith(alive: true),
      ],
    );
    expect(probes, 0);
    expect(merged.single.alive, isTrue);
  });
}
