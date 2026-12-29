import 'package:feature_live/src/domain/entities/live_stream.dart';
import 'package:feature_live/src/domain/entities/playback_state.dart';
import 'package:feature_live/src/presentation/player_controller.dart';
import 'package:flutter_test/flutter_test.dart';

import 'helpers/fakes.dart';

LiveStream _stream(String url) =>
    LiveStream(url: url, kind: LiveStreamKind.hls, origin: 'test');

void main() {
  final LiveStream a = _stream('https://a.example.com/1.m3u8');
  final LiveStream b = _stream('https://b.example.com/2.m3u8');

  test('首选线路打开失败时自动切到下一条并记忆', () async {
    final FakeSiteRepository siteRepository = FakeSiteRepository();
    final FakePlaybackEngine engine = FakePlaybackEngine()
      ..failing.add(a.url);
    final PlayerController controller = PlayerController(
      engine: engine,
      streams: <LiveStream>[a, b],
      startIndex: 0,
      siteRepository: siteRepository,
      matchKey: 'k',
    );

    await controller.start();

    expect(engine.opened, <String>[a.url, b.url]);
    expect(controller.currentIndex, 1);
    expect(controller.snapshot.phase, PlaybackPhase.playing);
    expect(controller.notice, contains('自动切换'));
    expect(siteRepository.lastGood['k'], b.url);

    controller.dispose();
    expect(engine.disposed, isTrue);
  });

  test('播放过程中出错同样自动切到下一条', () async {
    final FakeSiteRepository siteRepository = FakeSiteRepository();
    final FakePlaybackEngine engine = FakePlaybackEngine();
    final PlayerController controller = PlayerController(
      engine: engine,
      streams: <LiveStream>[a, b],
      startIndex: 0,
      siteRepository: siteRepository,
      matchKey: 'k',
    );

    await controller.start();
    expect(engine.opened, <String>[a.url]);

    engine.emitRuntimeError();
    await Future<void>.delayed(const Duration(milliseconds: 20));

    expect(engine.opened, <String>[a.url, b.url]);
    expect(controller.currentIndex, 1);
    expect(siteRepository.lastGood['k'], b.url);

    controller.dispose();
  });

  test('仅网页型线路时直接进入网页兜底播放', () async {
    final FakeSiteRepository siteRepository = FakeSiteRepository();
    final FakePlaybackEngine engine = FakePlaybackEngine();
    const LiveStream page = LiveStream(
      url: 'https://player.example.com/#/player?id=1',
      kind: LiveStreamKind.page,
      label: 'jrs直播',
    );
    final PlayerController controller = PlayerController(
      engine: engine,
      streams: const <LiveStream>[page],
      startIndex: 0,
      siteRepository: siteRepository,
      matchKey: 'k',
    );

    await controller.start();

    expect(engine.opened, isEmpty);
    expect(controller.current?.playable, isFalse);
    expect(controller.snapshot.phase, PlaybackPhase.playing);
    expect(controller.notice, contains('网页兜底'));
    expect(siteRepository.lastGood['k'], isNull);

    controller.dispose();
  });

  test('直连线路全部失败后自动切换为网页兜底', () async {
    final FakePlaybackEngine engine = FakePlaybackEngine()
      ..failing.addAll(<String>[a.url, b.url]);
    const LiveStream page = LiveStream(
      url: 'https://player.example.com/#/player?id=1',
      kind: LiveStreamKind.page,
      label: '网页兜底',
    );
    final PlayerController controller = PlayerController(
      engine: engine,
      streams: <LiveStream>[a, b, page],
      startIndex: 0,
      siteRepository: FakeSiteRepository(),
      matchKey: 'k',
    );

    await controller.start();

    expect(engine.opened, <String>[a.url, b.url]);
    expect(controller.currentIndex, 2);
    expect(controller.current?.playable, isFalse);
    expect(controller.snapshot.phase, PlaybackPhase.playing);
    expect(controller.notice, contains('网页兜底'));

    controller.dispose();
  });

  test('直连线路可用时不使用网页兜底', () async {
    final FakePlaybackEngine engine = FakePlaybackEngine();
    const LiveStream page = LiveStream(
      url: 'https://player.example.com/#/player?id=1',
      kind: LiveStreamKind.page,
      label: '网页兜底',
    );
    final PlayerController controller = PlayerController(
      engine: engine,
      streams: <LiveStream>[a, page],
      startIndex: 0,
      siteRepository: FakeSiteRepository(),
      matchKey: 'k',
    );

    await controller.start();

    expect(engine.opened, <String>[a.url]);
    expect(controller.currentIndex, 0);
    expect(controller.snapshot.phase, PlaybackPhase.playing);

    controller.dispose();
  });

  test('全部线路失败时给出提示并停留在错误态', () async {
    final FakePlaybackEngine engine = FakePlaybackEngine()
      ..failing.addAll(<String>[a.url, b.url]);
    final PlayerController controller = PlayerController(
      engine: engine,
      streams: <LiveStream>[a, b],
      startIndex: 0,
      siteRepository: FakeSiteRepository(),
      matchKey: 'k',
    );

    await controller.start();

    expect(engine.opened, <String>[a.url, b.url]);
    expect(controller.snapshot.isError, isTrue);
    expect(controller.notice, contains('全部线路均无法播放'));

    controller.dispose();
  });

  test('手动切线路与播放暂停切换', () async {
    final FakePlaybackEngine engine = FakePlaybackEngine();
    final PlayerController controller = PlayerController(
      engine: engine,
      streams: <LiveStream>[a, b],
      startIndex: 0,
      siteRepository: FakeSiteRepository(),
      matchKey: 'k',
    );

    await controller.start();
    await controller.switchTo(1);
    expect(controller.currentIndex, 1);
    expect(controller.notice, isNull);

    await controller.togglePlay();
    expect(engine.pauseCount, 1);
    await controller.togglePlay();
    expect(engine.playCount, 1);

    controller.dispose();
  });
}
