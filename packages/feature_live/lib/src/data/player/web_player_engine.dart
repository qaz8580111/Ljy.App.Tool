import 'dart:async';
import 'dart:convert';
import 'dart:js_interop';
import 'dart:ui_web' as ui_web;

import 'package:flutter/widgets.dart';
import 'package:web/web.dart' as web;

import '../../domain/entities/live_stream.dart';
import '../../domain/entities/playback_state.dart';
import '../../domain/services/stream_playback_engine.dart';

@JS('__ljyOpen')
external void _jsOpen(String videoId, String url, String kind);

@JS('__ljyClose')
external void _jsClose(String videoId);

@JS('__ljyState')
external String _jsState(String videoId);

@JS('__ljyControl')
external void _jsControl(String videoId, String command);

bool _glueInstalled = false;

/// 注入一次播放胶水脚本：按线路类型选择 hls.js / mpegts.js / 原生 video 播放。
void _ensureGlue() {
  if (_glueInstalled) return;
  _glueInstalled = true;
  final web.HTMLScriptElement script =
      web.document.createElement('script') as web.HTMLScriptElement;
  script.text = _glueScript;
  web.document.head?.appendChild(script);
}

/// Web 端播放内核：Chrome 不原生支持 HLS / FLV，由 hls.js 与 mpegts.js 在 `<video>` 上解码。
///
/// 原生端仍使用 [VideoPlayerPlaybackEngine]（AVPlayer / ExoPlayer），本文件只在 Web 编译产物中生效。
class WebPlaybackEngine implements StreamPlaybackEngine {
  WebPlaybackEngine() {
    _ensureGlue();
    _viewType = 'ljy-live-video-${identityHashCode(this)}';
    _elementId = 'ljy-video-${identityHashCode(this)}';
    ui_web.platformViewRegistry.registerViewFactory(_viewType, (int viewId) {
      final web.HTMLVideoElement video =
          web.document.createElement('video') as web.HTMLVideoElement;
      video
        ..setAttribute('id', _elementId)
        ..setAttribute('playsinline', 'true')
        ..setAttribute('webkit-playsinline', 'true')
        ..setAttribute('autoplay', 'true')
        ..setAttribute('preload', 'auto')
        ..setAttribute(
          'style',
          'width:100%;height:100%;background:#000;object-fit:contain;display:block;',
        );
      return video;
    });
  }

  late final String _viewType;
  late final String _elementId;
  final StreamController<PlaybackSnapshot> _snapshots =
      StreamController<PlaybackSnapshot>.broadcast();
  PlaybackSnapshot _snapshot = const PlaybackSnapshot();
  Timer? _poll;
  bool _disposed = false;

  @override
  PlaybackSnapshot get snapshot => _snapshot;

  @override
  Stream<PlaybackSnapshot> get snapshots => _snapshots.stream;

  @override
  Widget buildView() => HtmlElementView(viewType: _viewType);

  @override
  Future<void> open(
    LiveStream stream, {
    Duration timeout = const Duration(seconds: 8),
  }) async {
    if (_disposed) return;
    _emit(const PlaybackSnapshot(phase: PlaybackPhase.opening));
    final String kind = switch (stream.kind) {
      LiveStreamKind.hls => 'hls',
      LiveStreamKind.flv => 'flv',
      _ => 'file',
    };
    _jsOpen(_elementId, stream.url, kind);
    final DateTime deadline = DateTime.now().add(timeout);
    while (DateTime.now().isBefore(deadline)) {
      if (_disposed) return;
      await Future<void>.delayed(const Duration(milliseconds: 150));
      final _WebState state = _readState();
      if (state.isReady) {
        _emit(_snapshotFrom(state));
        _startPolling();
        return;
      }
      if (state.phase == 'error') {
        final String message = state.error.isEmpty ? '线路加载失败' : state.error;
        _emit(PlaybackSnapshot(phase: PlaybackPhase.error, error: message));
        throw StateError(message);
      }
      if (state.phase == 'buffering') {
        _emit(
          PlaybackSnapshot(
            phase: PlaybackPhase.buffering,
            aspectRatio: state.aspectRatio,
            volume: state.volume,
          ),
        );
      }
    }
    _emit(
      const PlaybackSnapshot(phase: PlaybackPhase.error, error: '线路加载超时'),
    );
    throw TimeoutException('线路加载超时');
  }

  @override
  Future<void> close() async {
    _poll?.cancel();
    _poll = null;
    if (_elementId.isNotEmpty) _jsClose(_elementId);
    _emit(const PlaybackSnapshot());
  }

  @override
  Future<void> play() async {
    _jsControl(_elementId, 'play');
  }

  @override
  Future<void> pause() async {
    _jsControl(_elementId, 'pause');
  }

  @override
  Future<void> setVolume(double volume) async {
    _jsControl(_elementId, volume > 0 ? 'unmute' : 'mute');
  }

  @override
  Future<void> dispose() async {
    if (_disposed) return;
    _disposed = true;
    _poll?.cancel();
    _poll = null;
    if (_elementId.isNotEmpty) _jsClose(_elementId);
    await _snapshots.close();
  }

  void _startPolling() {
    _poll?.cancel();
    _poll = Timer.periodic(const Duration(milliseconds: 300), (_) {
      if (_disposed) return;
      final _WebState state = _readState();
      if (!state.isReady && state.phase == 'idle') return;
      final PlaybackSnapshot next = _snapshotFrom(state);
      if (next.phase != _snapshot.phase ||
          next.aspectRatio != _snapshot.aspectRatio ||
          next.volume != _snapshot.volume ||
          next.error != _snapshot.error) {
        _emit(next);
      }
    });
  }

  _WebState _readState() {
    try {
      final Object? decoded = jsonDecode(_jsState(_elementId));
      if (decoded is Map) return _WebState.fromJson(decoded);
    } on Object {
      // 脚本尚未就绪时按 idle 处理。
    }
    return const _WebState();
  }

  PlaybackSnapshot _snapshotFrom(_WebState state) {
    final PlaybackPhase phase = switch (state.phase) {
      'opening' => PlaybackPhase.opening,
      'buffering' => PlaybackPhase.buffering,
      'playing' => PlaybackPhase.playing,
      'paused' => PlaybackPhase.paused,
      'ended' => PlaybackPhase.ended,
      'error' => PlaybackPhase.error,
      _ => PlaybackPhase.idle,
    };
    return PlaybackSnapshot(
      phase: phase,
      aspectRatio: state.aspectRatio,
      volume: state.volume,
      error: phase == PlaybackPhase.error
          ? (state.error.isEmpty ? '播放失败' : state.error)
          : null,
    );
  }

  void _emit(PlaybackSnapshot next) {
    if (_disposed) return;
    _snapshot = next;
    if (!_snapshots.isClosed) _snapshots.add(next);
  }
}

class _WebState {
  const _WebState({
    this.phase = 'idle',
    this.error = '',
    this.width = 0,
    this.height = 0,
    this.volume = 1,
  });

  factory _WebState.fromJson(Map<dynamic, dynamic> json) {
    return _WebState(
      phase: json['phase']?.toString() ?? 'idle',
      error: json['error']?.toString() ?? '',
      width: json['width'] is num ? (json['width'] as num).toDouble() : 0,
      height: json['height'] is num ? (json['height'] as num).toDouble() : 0,
      volume: json['volume'] is num ? (json['volume'] as num).toDouble() : 1,
    );
  }

  final String phase;
  final String error;
  final double width;
  final double height;
  final double volume;

  bool get isReady =>
      phase == 'playing' ||
      ((phase == 'paused' || phase == 'buffering') && width > 0);

  double get aspectRatio =>
      width > 0 && height > 0 ? width / height : 16 / 9;
}

/// 播放胶水脚本：局部加载本地 `vendor/` 下的解码库，失败时回退到公共 CDN。
const String _glueScript = r'''
(function () {
  if (window.__ljyPlayer) return;
  window.__ljyPlayer = true;
  var states = {};
  var pending = {};
  var hlsMap = {};
  var flvMap = {};
  var tokenSeed = 0;
  var libState = {};
  var libWaiters = {};

  var HLS_URLS = [
    'vendor/hls.min.js',
    'https://cdn.bootcdn.net/ajax/libs/hls.js/1.5.17/hls.min.js',
    'https://cdn.staticfile.net/hls.js/1.5.17/hls.min.js',
    'https://unpkg.com/hls.js@1.5.17/dist/hls.min.js',
    'https://cdnjs.cloudflare.com/ajax/libs/hls.js/1.5.17/hls.min.js'
  ];
  var FLV_URLS = [
    'vendor/mpegts.js',
    'https://unpkg.com/mpegts.js@1.7.3/dist/mpegts.js',
    'https://cdn.jsdelivr.net/npm/mpegts.js@1.7.3/dist/mpegts.js'
  ];

  function loadLib(urls, key, cb) {
    if (libState[key] === 'ready') { cb(null); return; }
    if (libState[key] === 'loading') { libWaiters[key].push(cb); return; }
    libState[key] = 'loading';
    libWaiters[key] = [cb];
    var index = 0;
    function finish(err) {
      var waiters = libWaiters[key] || [];
      libWaiters[key] = [];
      libState[key] = err ? 'failed' : 'ready';
      for (var i = 0; i < waiters.length; i++) waiters[i](err);
    }
    function next() {
      if (index >= urls.length) { finish(new Error('load failed')); return; }
      var url = urls[index++];
      var script = document.createElement('script');
      script.src = url;
      script.async = true;
      script.onload = function () { finish(null); };
      script.onerror = function () {
        if (script.parentNode) script.parentNode.removeChild(script);
        next();
      };
      document.head.appendChild(script);
    }
    next();
  }

  function bind(id, video) {
    if (video.__ljyBound) return;
    video.__ljyBound = true;
    function on(name, fn) {
      video.addEventListener(name, function () {
        var st = states[id];
        if (st) fn(st, video);
      });
    }
    on('playing', function (st) { st.phase = 'playing'; st.error = ''; });
    on('pause', function (st) {
      if (st.phase === 'playing' || st.phase === 'paused') st.phase = 'paused';
    });
    on('waiting', function (st) {
      if (st.phase === 'playing') st.phase = 'buffering';
    });
    on('ended', function (st) { st.phase = 'ended'; });
    on('error', function (st) { st.phase = 'error'; st.error = '视频源加载失败'; });
    on('loadedmetadata', function (st) {
      st.width = video.videoWidth || 0;
      st.height = video.videoHeight || 0;
    });
    on('volumechange', function (st) {
      st.volume = video.muted ? 0 : video.volume;
    });
  }

  function normalizeAspect(st, video) {
    if (st.width <= 0 && video.videoWidth > 0) {
      st.width = video.videoWidth;
      st.height = video.videoHeight;
    }
  }

  function startOpen(id, video, url, kind) {
    bind(id, video);
    var token = ++tokenSeed;
    var st = (states[id] = {
      token: token,
      phase: 'opening',
      error: '',
      width: 0,
      height: 0,
      volume: 1
    });
    video.muted = false;
    video.volume = 1;
    function alive() {
      var cur = states[id];
      return !!(cur && cur.token === token);
    }
    function fail(message) {
      if (!alive()) return;
      st.phase = 'error';
      st.error = message;
    }
    function autoplay() {
      if (!alive()) return;
      var attempt = null;
      try { attempt = video.play(); } catch (e) { attempt = null; }
      if (attempt && attempt.catch) {
        attempt.catch(function () {
          if (!alive() || video.muted) return;
          // 浏览器自动播放限制：先静音播放，用户可在控制条恢复声音。
          video.muted = true;
          st.volume = 0;
          var retry = null;
          try { retry = video.play(); } catch (e) { retry = null; }
          if (retry && retry.catch) {
            retry.catch(function () {
              if (alive() && st.phase === 'opening') st.phase = 'paused';
            });
          }
        });
      }
    }
    if (kind === 'hls') {
      loadLib(HLS_URLS, 'hls', function (err) {
        if (!alive()) return;
        if (err || !window.Hls) { fail('HLS 播放组件加载失败'); return; }
        var Hls = window.Hls;
        if (Hls.isSupported()) {
          var hls = new Hls({ enableWorker: true, backBufferLength: 30 });
          hlsMap[id] = hls;
          hls.on(Hls.Events.ERROR, function (event, data) {
            if (!alive() || !data || !data.fatal) return;
            fail(data.type === 'networkError' ? '网络错误，无法加载直播流' : '直播流解码失败');
          });
          hls.on(Hls.Events.MANIFEST_PARSED, function () { autoplay(); });
          hls.loadSource(url);
          hls.attachMedia(video);
          setTimeout(function () {
            if (alive() && st.phase === 'opening') autoplay();
          }, 1500);
        } else if (video.canPlayType('application/vnd.apple.mpegurl')) {
          video.src = url;
          video.addEventListener('loadedmetadata', function () {
            if (alive() && st.phase === 'opening') autoplay();
          }, { once: true });
          autoplay();
        } else {
          fail('当前浏览器不支持 HLS 播放');
        }
      });
    } else if (kind === 'flv') {
      loadLib(FLV_URLS, 'flv', function (err) {
        if (!alive()) return;
        if (err || !window.mpegts || !window.mpegts.isSupported()) {
          fail('FLV 播放组件加载失败');
          return;
        }
        var player = window.mpegts.createPlayer(
          { type: 'flv', url: url, isLive: true, cors: true },
          { enableWorker: true, enableStashBuffer: false, lazyLoad: false }
        );
        flvMap[id] = player;
        player.on(window.mpegts.Events.ERROR, function () {
          fail('直播流加载失败');
        });
        player.attachMediaElement(video);
        player.load();
        autoplay();
      });
    } else {
      video.src = url;
      video.addEventListener('loadedmetadata', function () {
        if (alive() && st.phase === 'opening') autoplay();
      }, { once: true });
      video.addEventListener('loadeddata', function () {
        normalizeAspect(st, video);
      });
      autoplay();
    }
    video.addEventListener('loadedmetadata', function () {
      normalizeAspect(st, video);
    });
  }

  function close(id) {
    delete pending[id];
    delete states[id];
    var hls = hlsMap[id];
    if (hls) {
      try { hls.destroy(); } catch (e) {}
      delete hlsMap[id];
    }
    var flv = flvMap[id];
    if (flv) {
      try { flv.pause(); flv.unload(); flv.detachMediaElement(); flv.destroy(); } catch (e) {}
      delete flvMap[id];
    }
    var video = document.getElementById(id);
    if (video) {
      try {
        video.pause();
        video.removeAttribute('src');
        video.load();
      } catch (e) {}
    }
  }

  function tryStart(id) {
    var job = pending[id];
    if (!job) return;
    var video = document.getElementById(id);
    if (!video) return;
    delete pending[id];
    startOpen(id, video, job.url, job.kind);
  }

  setInterval(function () {
    for (var id in pending) {
      if (Object.prototype.hasOwnProperty.call(pending, id)) tryStart(id);
    }
  }, 100);

  window.__ljyOpen = function (id, url, kind) {
    close(id);
    pending[id] = { url: url, kind: kind };
    tryStart(id);
  };
  window.__ljyClose = close;
  window.__ljyState = function (id) {
    var st = states[id];
    if (!st) return JSON.stringify({ phase: 'idle' });
    var video = document.getElementById(id);
    if (video && st.width <= 0 && video.videoWidth > 0) {
      st.width = video.videoWidth;
      st.height = video.videoHeight;
    }
    return JSON.stringify(st);
  };
  window.__ljyControl = function (id, command) {
    var video = document.getElementById(id);
    var st = states[id];
    if (!video) return;
    if (command === 'play') {
      var p = video.play();
      if (p && p.catch) p.catch(function () {});
    } else if (command === 'pause') {
      video.pause();
    } else if (command === 'mute') {
      video.muted = true;
      if (st) st.volume = 0;
    } else if (command === 'unmute') {
      video.muted = false;
      video.volume = 1;
      if (st) st.volume = 1;
    }
  };
})();
''';
