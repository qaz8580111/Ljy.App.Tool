import 'package:feature_live/src/domain/entities/live_match.dart';
import 'package:feature_live/src/domain/entities/live_stream.dart';
import 'package:feature_live/src/presentation/live_sources_controller.dart';
import 'package:feature_live/src/utils/live_error.dart';
import 'package:feature_live/src/utils/stream_url_utils.dart';
import 'package:flutter_test/flutter_test.dart';

import 'helpers/fakes.dart';

const LiveMatch _match = LiveMatch(
  id: 'm1',
  title: '湖人 VS 勇士',
  detailUrl: 'https://agg.example.com/match/1',
);

LiveStream _stream(String url) =>
    LiveStream(url: url, kind: LiveStreamKind.hls, origin: 'test');

void main() {
  test('静态解析与嗅探结果增量合并，结束后停止嗅探', () async {
    final FakeStreamRepository repository = FakeStreamRepository()
      ..staticStreams = <LiveStream>[_stream('https://static.example.com/a.m3u8')];
    final FakeSniffer sniffer = FakeSniffer();
    final LiveSourcesController controller = LiveSourcesController(
      match: _match,
      repository: repository,
      siteRepository: FakeSiteRepository(),
      sniffer: sniffer,
      resolver: FakePageMediaResolver(),
    );

    await controller.start();
    expect(controller.streams, hasLength(1));
    expect(controller.sniffing, isTrue);
    expect(sniffer.createCalls, 1);
    expect(sniffer.lastPageUri.toString(), _match.detailUrl);

    sniffer.session.emit(_stream('https://sniff.example.com/b.m3u8'));
    await Future<void>.delayed(const Duration(milliseconds: 600));
    expect(controller.streams, hasLength(2));

    sniffer.session.finish();
    await Future<void>.delayed(const Duration(milliseconds: 20));
    expect(controller.sniffing, isFalse);

    controller.dispose();
    expect(sniffer.session.disposed, isTrue);
  });

  test('静态解析失败不影响嗅探兜底', () async {
    final FakeStreamRepository repository = FakeStreamRepository()
      ..streamsError = const LiveException('页面请求失败（403）');
    final FakeSniffer sniffer = FakeSniffer();
    final LiveSourcesController controller = LiveSourcesController(
      match: _match,
      repository: repository,
      siteRepository: FakeSiteRepository(),
      sniffer: sniffer,
      resolver: FakePageMediaResolver(),
    );

    await controller.start();
    expect(controller.error, contains('403'));
    expect(controller.sniffing, isTrue);

    sniffer.session.emit(_stream('https://sniff.example.com/b.m3u8'));
    await Future<void>.delayed(const Duration(milliseconds: 600));
    expect(controller.streams, hasLength(1));

    controller.dispose();
  });

  test('平台不支持嗅探时直接结束嗅探状态', () async {
    final FakeSniffer sniffer = FakeSniffer(
      session: FakeSniffSession(supported: false),
    );
    final LiveSourcesController controller = LiveSourcesController(
      match: _match,
      repository: FakeStreamRepository(),
      siteRepository: FakeSiteRepository(),
      sniffer: sniffer,
      resolver: FakePageMediaResolver(),
    );

    await controller.start();
    expect(controller.sniffing, isFalse);
    controller.dispose();
  });

  test('网页型线路自动深度嗅探出直连媒体', () async {
    final FakeStreamRepository repository = FakeStreamRepository()
      ..staticStreams = <LiveStream>[
        const LiveStream(
          url: 'https://player.example.com/#/player?id=1',
          kind: LiveStreamKind.page,
          label: 'jrs直播',
        ),
      ];
    final FakeSniffSession deep = FakeSniffSession();
    final FakeSniffer sniffer = FakeSniffer(
      builder: (Uri uri) =>
          uri.host == 'player.example.com' ? deep : FakeSniffSession(),
    );
    final LiveSourcesController controller = LiveSourcesController(
      match: _match,
      repository: repository,
      siteRepository: FakeSiteRepository(),
      sniffer: sniffer,
      resolver: FakePageMediaResolver(),
    );

    final Future<void> pending = controller.start();
    await Future<void>.delayed(const Duration(milliseconds: 10));
    // 网页型线路只作为解析线索与兜底，不进入直连列表。
    expect(controller.streams, isEmpty);
    expect(controller.fallbackStreams, hasLength(1));
    expect(sniffer.lastPageUri.toString(), contains('player.example.com'));

    deep.emit(
      const LiveStream(
        url: 'https://cdn.example.com/direct.m3u8',
        kind: LiveStreamKind.hls,
        label: '线路 1',
      ),
    );
    deep.finish();
    await pending;

    expect(
      controller.streams.any((LiveStream s) => s.kind == LiveStreamKind.hls),
      isTrue,
    );
    expect(controller.sniffing, isFalse);
    controller.dispose();
  });

  test('网页型线路携带的 User-Agent 会传给嗅探器', () async {
    final FakeStreamRepository repository = FakeStreamRepository()
      ..staticStreams = <LiveStream>[
        const LiveStream(
          url: 'https://player.hxrvy.com/#/player?id=1',
          kind: LiveStreamKind.page,
          label: 'jrs直播',
          headers: <String, String>{'User-Agent': kLiveDesktopUserAgent},
        ),
      ];
    final FakeSniffSession deep = FakeSniffSession();
    final FakeSniffer sniffer = FakeSniffer(
      builder: (Uri uri) =>
          uri.host == 'player.hxrvy.com' ? deep : FakeSniffSession(),
    );
    final LiveSourcesController controller = LiveSourcesController(
      match: _match,
      repository: repository,
      siteRepository: FakeSiteRepository(),
      sniffer: sniffer,
      resolver: FakePageMediaResolver(),
    );

    final Future<void> pending = controller.start();
    await Future<void>.delayed(const Duration(milliseconds: 10));
    expect(sniffer.lastUserAgent, kLiveDesktopUserAgent);

    deep.emit(
      const LiveStream(
        url: 'https://bf.example.cn/live/5040780.m3u8?txSecret=abc',
        kind: LiveStreamKind.hls,
        label: '线路 1',
      ),
    );
    deep.finish();
    await pending;
    expect(controller.streams, hasLength(1));
    controller.dispose();
  });

  test('选中线路置顶并记忆，可判断上次可用', () async {
    final FakeStreamRepository repository = FakeStreamRepository()
      ..staticStreams = <LiveStream>[
        _stream('https://a.example.com/1.m3u8'),
        _stream('https://b.example.com/2.m3u8'),
      ];
    final FakeSiteRepository siteRepository = FakeSiteRepository();
    final LiveSourcesController controller = LiveSourcesController(
      match: _match,
      repository: repository,
      siteRepository: siteRepository,
      sniffer: FakeSniffer(session: FakeSniffSession(supported: false)),
      resolver: FakePageMediaResolver(),
    );

    await controller.start();
    final LiveStream second = controller.streams[1];
    await controller.rememberSelection(second);

    expect(controller.streams.first.url, second.url);
    expect(controller.isLastGood(second), isTrue);
    expect(siteRepository.lastGood[_match.key], second.url);

    controller.dispose();
  });

  test('Web 端网页线路交由解析器转为直连媒体并移除原网页线路', () async {
    final FakeStreamRepository repository = FakeStreamRepository()
      ..staticStreams = <LiveStream>[
        const LiveStream(
          url: 'https://player.example.com/p1',
          kind: LiveStreamKind.page,
          label: 'jrs直播',
        ),
      ];
    final FakePageMediaResolver resolver = FakePageMediaResolver(
      supported: true,
      results: <String, List<LiveStream>>{
        'https://player.example.com/p1': <LiveStream>[
          const LiveStream(
            url: 'https://cdn.example.com/live.m3u8',
            kind: LiveStreamKind.hls,
            label: 'jrs直播 · 线路 1',
          ),
        ],
      },
    );
    final LiveSourcesController controller = LiveSourcesController(
      match: _match,
      repository: repository,
      siteRepository: FakeSiteRepository(),
      sniffer: FakeSniffer(session: FakeSniffSession(supported: false)),
      resolver: resolver,
    );

    await controller.start();
    expect(resolver.resolvedUrls, <String>['https://player.example.com/p1']);
    expect(controller.streams, hasLength(1));
    expect(controller.streams.single.kind, LiveStreamKind.hls);
    expect(controller.streams.single.url, 'https://cdn.example.com/live.m3u8');
    expect(controller.sniffing, isFalse);
    controller.dispose();
  });

  test('Web 端静态解析为空时把详情页作为网页线路交给解析器', () async {
    final FakeStreamRepository repository = FakeStreamRepository();
    final FakePageMediaResolver resolver = FakePageMediaResolver(
      supported: true,
      results: <String, List<LiveStream>>{
        _match.detailUrl: <LiveStream>[
          const LiveStream(
            url: 'https://cdn.example.com/live/1.flv',
            kind: LiveStreamKind.flv,
          ),
        ],
      },
    );
    final LiveSourcesController controller = LiveSourcesController(
      match: _match,
      repository: repository,
      siteRepository: FakeSiteRepository(),
      sniffer: FakeSniffer(session: FakeSniffSession(supported: false)),
      resolver: resolver,
    );

    await controller.start();
    expect(resolver.resolvedUrls, <String>[_match.detailUrl]);
    expect(controller.streams, hasLength(1));
    expect(controller.streams.single.kind, LiveStreamKind.flv);
    expect(controller.sniffing, isFalse);
    controller.dispose();
  });

  test('Web 端解析失败时保留网页兜底但不进入直连列表', () async {
    final FakeStreamRepository repository = FakeStreamRepository()
      ..staticStreams = <LiveStream>[
        const LiveStream(
          url: 'https://player.example.com/p2',
          kind: LiveStreamKind.page,
          label: '网页线路',
        ),
      ];
    final LiveSourcesController controller = LiveSourcesController(
      match: _match,
      repository: repository,
      siteRepository: FakeSiteRepository(),
      sniffer: FakeSniffer(session: FakeSniffSession(supported: false)),
      resolver: FakePageMediaResolver(supported: true),
    );

    await controller.start();
    expect(controller.streams, isEmpty);
    expect(controller.fallbackStreams, hasLength(1));
    expect(controller.fallbackStreams.single.url, 'https://player.example.com/p2');
    expect(controller.playerStreams, hasLength(1));
    expect(controller.sniffing, isFalse);
    controller.dispose();
  });

  test('接口型详情地址不启动详情嗅探，纯网页兜底不做深度嗅探', () async {
    final FakeStreamRepository repository = FakeStreamRepository()
      ..staticStreams = <LiveStream>[
        _stream('https://cdn.example.com/live.flv'),
        const LiveStream(
          url: 'https://site.example.com/',
          kind: LiveStreamKind.page,
          label: '网页兜底',
          origin: 'page',
        ),
      ];
    final FakeSniffer sniffer = FakeSniffer();
    final LiveSourcesController controller = LiveSourcesController(
      match: const LiveMatch(
        id: 'anlan:1',
        title: 'A VS B',
        detailUrl:
            'https://site.example.com/prod-api/match/detail?mid=1&type=2',
      ),
      repository: repository,
      siteRepository: FakeSiteRepository(),
      sniffer: sniffer,
      resolver: FakePageMediaResolver(),
    );

    await controller.start();
    expect(sniffer.createCalls, 0);
    expect(controller.streams, hasLength(1));
    expect(controller.fallbackStreams, hasLength(1));
    expect(controller.sniffing, isFalse);
    controller.dispose();
  });

  test('直连与网页线路混合时只展示直连，解析出的网页线路增量合并', () async {
    final FakeStreamRepository repository = FakeStreamRepository()
      ..staticStreams = <LiveStream>[
        _stream('https://cdn.example.com/direct.m3u8'),
        const LiveStream(
          url: 'https://player.example.com/p3',
          kind: LiveStreamKind.page,
          label: 'jrs直播',
        ),
      ];
    final FakePageMediaResolver resolver = FakePageMediaResolver(
      supported: true,
      results: <String, List<LiveStream>>{
        'https://player.example.com/p3': <LiveStream>[
          const LiveStream(
            url: 'https://cdn.example.com/resolved.flv',
            kind: LiveStreamKind.flv,
            label: 'jrs直播 · 线路 1',
          ),
        ],
      },
    );
    final LiveSourcesController controller = LiveSourcesController(
      match: _match,
      repository: repository,
      siteRepository: FakeSiteRepository(),
      sniffer: FakeSniffer(session: FakeSniffSession(supported: false)),
      resolver: resolver,
    );

    await controller.start();
    expect(controller.streams, hasLength(2));
    expect(
      controller.streams.every((LiveStream s) => s.playable),
      isTrue,
    );
    expect(
      controller.streams.any((LiveStream s) => s.kind == LiveStreamKind.flv),
      isTrue,
    );
    // 网页线路留在兜底列表，并在交给播放页时排在直连线路之后。
    expect(controller.fallbackStreams, hasLength(1));
    final List<LiveStream> ordered = controller.playerStreams;
    expect(ordered, hasLength(3));
    expect(ordered.last.kind, LiveStreamKind.page);
    expect(ordered.take(2).every((LiveStream s) => s.playable), isTrue);
    controller.dispose();
  });
}
