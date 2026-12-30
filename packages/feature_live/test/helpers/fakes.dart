import 'dart:async';

import 'package:feature_live/src/domain/entities/live_match.dart';
import 'package:feature_live/src/domain/entities/live_site.dart';
import 'package:feature_live/src/domain/entities/live_source_option.dart';
import 'package:feature_live/src/domain/entities/live_stream.dart';
import 'package:feature_live/src/domain/entities/playback_state.dart';
import 'package:feature_live/src/domain/repositories/live_site_repository.dart';
import 'package:feature_live/src/domain/repositories/live_source_options_repository.dart';
import 'package:feature_live/src/domain/repositories/live_stream_repository.dart';
import 'package:feature_live/src/domain/services/page_media_resolver.dart';
import 'package:feature_live/src/domain/services/stream_playback_engine.dart';
import 'package:feature_live/src/domain/services/stream_sniffer.dart';
import 'package:flutter/widgets.dart';

/// 内存版本地记忆：替代 SharedPreferences，便于控制器单测。
class FakeSiteRepository implements LiveSiteRepository {
  final List<LiveSite> sites = <LiveSite>[];
  final List<String> teams = <String>[];
  final Map<String, String> lastGood = <String, String>{};

  @override
  Future<List<LiveSite>> recentSites() async => List<LiveSite>.of(sites);

  @override
  Future<void> rememberSite(LiveSite site) async {
    sites.removeWhere((LiveSite item) => item.url == site.url);
    sites.insert(0, site);
  }

  @override
  Future<List<String>> favoriteTeams() async => List<String>.of(teams);

  @override
  Future<void> saveFavoriteTeams(List<String> value) async {
    teams
      ..clear()
      ..addAll(value);
  }

  @override
  Future<String?> lastGoodUrl(String matchKey) async => lastGood[matchKey];

  @override
  Future<void> rememberGoodStream(String matchKey, String url) async {
    lastGood[matchKey] = url;
  }
}

/// 直播源下拉选项仓储替身：可配置返回列表或抛错，并记录调用次数。
class FakeSourceOptionsRepository implements LiveSourceOptionsRepository {
  FakeSourceOptionsRepository({
    this.options = const <LiveSourceOption>[],
    this.error,
  });

  List<LiveSourceOption> options;
  Object? error;
  int calls = 0;

  @override
  Future<List<LiveSourceOption>> loadOptions() async {
    calls++;
    final Object? failure = error;
    if (failure != null) throw failure;
    return options;
  }
}

/// 可编程的仓储替身：记录调用并按配置返回或抛错。
class FakeStreamRepository implements LiveStreamRepository {
  List<LiveMatch> matches = <LiveMatch>[];
  Object? matchesError;
  List<LiveStream> staticStreams = <LiveStream>[];
  Object? streamsError;
  int fetchMatchesCalls = 0;
  int fetchStreamsCalls = 0;
  int mergeCalls = 0;
  Uri? lastSiteUri;

  @override
  Future<List<LiveMatch>> fetchMatches(Uri siteUri) async {
    fetchMatchesCalls++;
    lastSiteUri = siteUri;
    final Object? failure = matchesError;
    if (failure != null) throw failure;
    return matches;
  }

  @override
  Future<List<LiveStream>> fetchStreams(LiveMatch match) async {
    fetchStreamsCalls++;
    final Object? failure = streamsError;
    if (failure != null) throw failure;
    return staticStreams;
  }

  @override
  Future<List<LiveStream>> mergeStreams(
    Iterable<LiveStream> incoming, {
    Iterable<LiveStream> existing = const <LiveStream>[],
    String matchKey = '',
  }) async {
    mergeCalls++;
    final Map<String, LiveStream> merged = <String, LiveStream>{};
    for (final LiveStream stream in <LiveStream>[...existing, ...incoming]) {
      merged.putIfAbsent(stream.url, () => stream);
    }
    return merged.values.toList(growable: false);
  }
}

class FakeSniffer implements StreamSniffer {
  FakeSniffer({FakeSniffSession? session, this.builder})
    : session = session ?? FakeSniffSession();

  final FakeSniffSession session;

  /// 需要按地址区分会话（如网页型线路深度嗅探）时使用。
  final FakeSniffSession Function(Uri pageUri)? builder;
  int createCalls = 0;
  Uri? lastPageUri;

  @override
  StreamSniffSession createSession(
    Uri pageUri, {
    Duration timeout = const Duration(seconds: 20),
    String? userAgent,
  }) {
    createCalls++;
    lastPageUri = pageUri;
    lastUserAgent = userAgent;
    return builder?.call(pageUri) ?? session;
  }

  String? lastUserAgent;
}

class FakeSniffSession implements StreamSniffSession {
  FakeSniffSession({this.supported = true});

  final bool supported;
  final StreamController<LiveStream> _captured =
      StreamController<LiveStream>.broadcast();
  final Completer<List<LiveStream>> _done = Completer<List<LiveStream>>();
  final List<LiveStream> all = <LiveStream>[];
  bool disposed = false;

  @override
  Stream<LiveStream> get captured => _captured.stream;

  @override
  Future<List<LiveStream>> get done => _done.future;

  @override
  bool get isSupported => supported;

  void emit(LiveStream stream) {
    all.add(stream);
    _captured.add(stream);
  }

  void finish() {
    if (!_done.isCompleted) _done.complete(List<LiveStream>.unmodifiable(all));
  }

  @override
  Future<void> stop() async => finish();

  @override
  Future<void> dispose() async {
    disposed = true;
    finish();
    await _captured.close();
  }
}

/// 网页播放页解析器替身：按网页线路地址返回预设的直连媒体。
class FakePageMediaResolver implements PageMediaResolver {
  FakePageMediaResolver({
    this.supported = false,
    this.results = const <String, List<LiveStream>>{},
  });

  final bool supported;
  final Map<String, List<LiveStream>> results;
  final List<String> resolvedUrls = <String>[];

  @override
  bool get isSupported => supported;

  @override
  Future<List<LiveStream>> resolve(LiveStream page) async {
    resolvedUrls.add(page.url);
    return results[page.url] ?? const <LiveStream>[];
  }
}

/// 播放内核替身：按配置让指定线路打开失败，并可模拟播放中出错。
class FakePlaybackEngine implements StreamPlaybackEngine {
  final StreamController<PlaybackSnapshot> _snapshots =
      StreamController<PlaybackSnapshot>.broadcast();
  PlaybackSnapshot _snapshot = const PlaybackSnapshot();
  final List<String> opened = <String>[];
  final Set<String> failing = <String>{};
  int playCount = 0;
  int pauseCount = 0;
  bool disposed = false;

  @override
  PlaybackSnapshot get snapshot => _snapshot;

  @override
  Stream<PlaybackSnapshot> get snapshots => _snapshots.stream;

  @override
  Widget buildView() => const SizedBox.shrink();

  @override
  Future<void> open(
    LiveStream stream, {
    Duration timeout = const Duration(seconds: 8),
  }) async {
    opened.add(stream.url);
    if (failing.contains(stream.url)) {
      _emit(const PlaybackSnapshot(phase: PlaybackPhase.error, error: '线路加载失败'));
      throw StateError('open failed');
    }
    _emit(const PlaybackSnapshot(phase: PlaybackPhase.playing));
  }

  @override
  Future<void> close() async {
    _emit(const PlaybackSnapshot());
  }

  @override
  Future<void> play() async {
    playCount++;
    _emit(const PlaybackSnapshot(phase: PlaybackPhase.playing));
  }

  @override
  Future<void> pause() async {
    pauseCount++;
    _emit(const PlaybackSnapshot(phase: PlaybackPhase.paused));
  }

  @override
  Future<void> setVolume(double volume) async {}

  @override
  Future<void> dispose() async {
    disposed = true;
    await _snapshots.close();
  }

  /// 模拟播放过程中出错（如直播断流）。
  void emitRuntimeError() {
    _emit(const PlaybackSnapshot(phase: PlaybackPhase.error, error: '直播断流'));
  }

  void _emit(PlaybackSnapshot next) {
    _snapshot = next;
    if (!_snapshots.isClosed) _snapshots.add(next);
  }
}
