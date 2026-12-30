// 本地开发代理：仅用于 Web 预览（浏览器跨域限制），iOS 真机不需要。
// 启动：dart run packages/feature_live/tool/live_dev_proxy.dart [端口，默认 8787]
// 用法：
//   GET /?url=<目标地址>[&referer=<来源页>]   转发网页/接口（直连失败或 403 时自动回退无头浏览器渲染）
//   GET /resolve?url=<播放页地址>              用无头浏览器打开播放页，抓取其真实媒体地址（m3u8/flv/mp4）
//   GET /health                                健康检查
// 可通过环境变量 LIVE_CHROME_PATH 指定 Chrome / Edge 可执行文件路径。
import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

const String _ua =
    'Mozilla/5.0 (iPhone; CPU iPhone OS 17_0 like Mac OS X) '
    'AppleWebKit/605.1.15 (KHTML, like Gecko) Version/17.0 Mobile/15E148 Safari/604.1';

final RegExp _mediaUrlPattern = RegExp(
  r'\.(?:m3u8|flv|mp4|m4s)(?:[?#]|$)',
  caseSensitive: false,
);

/// 无头浏览器渲染 / 解析单次耗时数秒，重复访问同一页面时做短时缓存显著提速。
const Duration _chromeCacheTtl = Duration(seconds: 90);

class _CacheEntry<T> {
  _CacheEntry(this.value) : expiresAt = DateTime.now().add(_chromeCacheTtl);

  final T value;
  final DateTime expiresAt;

  bool get expired => DateTime.now().isAfter(expiresAt);
}

final Map<String, _CacheEntry<String>> _chromeHtmlCache =
    <String, _CacheEntry<String>>{};
final Map<String, _CacheEntry<Map<String, Object?>>> _resolveCache =
    <String, _CacheEntry<Map<String, Object?>>>{};
final Map<String, Future<Map<String, Object?>>> _resolveInflight =
    <String, Future<Map<String, Object?>>>{};

T? _cacheGet<T>(Map<String, _CacheEntry<T>> cache, String key) {
  final _CacheEntry<T>? entry = cache[key];
  if (entry == null) return null;
  if (entry.expired) {
    cache.remove(key);
    return null;
  }
  return entry.value;
}

void _cachePut<T>(Map<String, _CacheEntry<T>> cache, String key, T value) {
  if (cache.length >= 32) {
    cache.removeWhere(
      (String _, _CacheEntry<T> entry) => entry.expired,
    );
    if (cache.length >= 32) cache.remove(cache.keys.first);
  }
  cache[key] = _CacheEntry<T>(value);
}
Future<void> main(List<String> args) async {
  final int port = args.isNotEmpty ? int.tryParse(args.first) ?? 8787 : 8787;
  final HttpServer server = await HttpServer.bind(
    InternetAddress.loopbackIPv4,
    port,
  );
  stdout.writeln(
    '[live-proxy] 已启动：http://127.0.0.1:$port/?url=<目标地址>',
  );
  stdout.writeln('[live-proxy] 保持该窗口运行，然后在浏览器里预览 App 即可。');
  final HttpClient client = HttpClient()
    ..connectionTimeout = const Duration(seconds: 15)
    ..userAgent = _ua;
  await for (final HttpRequest request in server) {
    // 每个请求独立容错：单个请求（含浏览器取消/刷新）失败绝不能影响代理进程。
    unawaited(_handleSafely(request, client));
  }
}

Future<void> _handleSafely(HttpRequest request, HttpClient client) async {
  try {
    await _handle(request, client);
  } on Object catch (error) {
    // 兜底：任何未预料的异常都只记录日志，代理继续服务。
    stdout.writeln('[live-proxy] 请求异常：$error');
  }
}

void _applyCors(HttpResponse response) {
  response.headers
    ..set('Access-Control-Allow-Origin', '*')
    ..set('Access-Control-Allow-Headers', '*')
    ..set('Access-Control-Allow-Methods', 'GET,HEAD,OPTIONS');
}

Future<void> _handle(HttpRequest request, HttpClient client) async {
  final HttpResponse response = request.response;
  // 浏览器取消/刷新页面时连接会提前关闭，这里吞掉，避免产生未处理异常。
  unawaited(response.done.catchError((Object _) => response));
  bool headersCommitted = false;
  try {
    _applyCors(response);
    if (request.method == 'OPTIONS') {
      response.statusCode = HttpStatus.noContent;
      await response.close();
      return;
    }
    if (request.uri.path == '/health') {
      response.write('ok');
      await response.close();
      return;
    }
    if (request.uri.path == '/resolve') {
      await _handleResolve(request, response);
      return;
    }
    final String raw = request.uri.queryParameters['url'] ?? '';
    final Uri? target = Uri.tryParse(raw);
    if (target == null ||
        (target.scheme != 'http' && target.scheme != 'https') ||
        target.host.isEmpty) {
      response.statusCode = HttpStatus.badRequest;
      response.write('缺少合法的 url 参数');
      await response.close();
      return;
    }
    final String referer = request.uri.queryParameters['referer'] ?? '';
    final String ua = request.uri.queryParameters['ua'] ?? '';
    final _FetchResult direct = await _fetchDirect(
      client,
      target,
      referer: referer,
      range: request.headers.value('range') ?? '',
      accept: request.headers.value('accept') ?? '',
      userAgent: ua,
    );
    _FetchResult result = direct;
    final bool needChrome =
        request.uri.queryParameters['chrome'] == '1' ||
        direct.error != null ||
        direct.status == 403 ||
        direct.status == 429 ||
        direct.status == 503;
    if (needChrome) {
      // 部分站点对 Dart HttpClient 做 TLS/指纹级拦截，回退到本机无头浏览器渲染。
      final String cacheKey = ua.isEmpty ? target.toString() : '$target|$ua';
      String? rendered = _cacheGet(_chromeHtmlCache, cacheKey);
      if (rendered == null) {
        rendered = await _fetchViaChrome(target, userAgent: ua);
        if (rendered != null) _cachePut(_chromeHtmlCache, cacheKey, rendered);
      }
      if (rendered != null) {
        result = _FetchResult.html(rendered);
      } else if (direct.error != null) {
        response.statusCode = HttpStatus.badGateway;
        response.headers.set('content-type', 'text/plain; charset=utf-8');
        response.write('代理请求失败：${direct.error}');
        await response.close();
        return;
      }
    }
    response.statusCode = result.status;
    if (result.contentType.isNotEmpty) {
      response.headers.set('content-type', result.contentType);
    }
    response.headers.set('content-length', '${result.bytes.length}');
    response.headers.set('Cache-Control', 'no-store');
    if (result.viaChrome) response.headers.set('x-live-fetch', 'chrome');
    headersCommitted = true;
    response.add(result.bytes);
    await response.close();
  } on Object catch (error) {
    if (headersCommitted) {
      // 响应已开始输出（常见于浏览器取消请求、切换页面或超时中断），
      // 此时不能再改状态码，直接结束该连接即可。
      try {
        await response.close();
      } on Object {
        // 忽略：连接已被对端关闭。
      }
      return;
    }
    try {
      response.statusCode = HttpStatus.badGateway;
      response.headers.set('content-type', 'text/plain; charset=utf-8');
      response.write('代理请求失败：$error');
      await response.close();
    } on Object {
      // 写入失败响应时连接已断开，忽略即可。
    }
  }
}

class _FetchResult {
  const _FetchResult({
    required this.status,
    required this.contentType,
    required this.bytes,
    this.error,
    this.viaChrome = false,
  });

  factory _FetchResult.html(String html) => _FetchResult(
    status: HttpStatus.ok,
    contentType: 'text/html; charset=utf-8',
    bytes: utf8.encode(html),
    viaChrome: true,
  );

  final int status;
  final String contentType;
  final List<int> bytes;
  final String? error;
  final bool viaChrome;
}

Future<_FetchResult> _fetchDirect(
  HttpClient client,
  Uri target, {
  required String referer,
  required String range,
  required String accept,
  String userAgent = '',
}) async {
  try {
    final HttpClientRequest upstream = await client.getUrl(target);
    upstream.followRedirects = true;
    upstream.maxRedirects = 5;
    if (userAgent.isNotEmpty) {
      upstream.headers.set(HttpHeaders.userAgentHeader, userAgent);
    }
    if (referer.isNotEmpty) upstream.headers.set('Referer', referer);
    if (range.isNotEmpty) upstream.headers.set('Range', range);
    if (accept.isNotEmpty) upstream.headers.set('Accept', accept);
    upstream.headers.set('Accept-Language', 'zh-CN,zh;q=0.9');
    final HttpClientResponse upstreamResponse = await upstream.close();
    final String contentType =
        upstreamResponse.headers.value('content-type') ?? '';
    final bool mediaBody =
        contentType.startsWith('video/') || contentType.startsWith('audio/');
    // 探活只带 Range 取极少字节；直播媒体流永不结束，读满上限即断开，避免无限缓存。
    final int maxBytes = mediaBody
        ? 64 * 1024
        : 8 * 1024 * 1024;
    final BytesBuilder builder = BytesBuilder(copy: false);
    int received = 0;
    await for (final List<int> chunk in upstreamResponse) {
      builder.add(chunk);
      received += chunk.length;
      if (received >= maxBytes || (range.isNotEmpty && received > 0)) break;
    }
    return _FetchResult(
      status: upstreamResponse.statusCode,
      contentType: contentType,
      bytes: builder.takeBytes(),
    );
  } on Object catch (error) {
    return _FetchResult(
      status: HttpStatus.badGateway,
      contentType: '',
      bytes: const <int>[],
      error: '$error',
    );
  }
}

// ---------------------------------------------------------------------------
// 无头浏览器能力
// ---------------------------------------------------------------------------

String? _chromeExecutable() {
  final String env = Platform.environment['LIVE_CHROME_PATH'] ?? '';
  final List<String> candidates = <String>[
    env,
    r'C:\Program Files\Google\Chrome\Application\chrome.exe',
    r'C:\Program Files (x86)\Google\Chrome\Application\chrome.exe',
    r'C:\Program Files (x86)\Microsoft\Edge\Application\msedge.exe',
    r'C:\Program Files\Microsoft\Edge\Application\msedge.exe',
    '/Applications/Google Chrome.app/Contents/MacOS/Google Chrome',
    '/usr/bin/google-chrome',
    '/usr/bin/chromium',
  ];
  for (final String path in candidates) {
    if (path.isEmpty) continue;
    if (File(path).existsSync()) return path;
  }
  return null;
}

Future<void> _killProcessTree(Process process) async {
  try {
    if (Platform.isWindows) {
      await Process.run('taskkill', <String>[
        '/PID',
        '${process.pid}',
        '/T',
        '/F',
      ]).timeout(const Duration(seconds: 5));
    } else {
      process.kill(ProcessSignal.sigkill);
    }
  } on Object {
    try {
      process.kill();
    } on Object {
      // 进程已退出。
    }
  }
}

void _cleanupProfile(Directory profile) {
  try {
    if (profile.existsSync()) profile.deleteSync(recursive: true);
  } on Object {
    // Chrome 可能仍持有临时目录句柄，留待系统回收。
  }
}

/// 无头浏览器渲染页面后输出 DOM；用于 TLS 被拦截或必须靠 JS 渲染的站点。
Future<String?> _fetchViaChrome(Uri target, {String userAgent = ''}) async {
  final String? chrome = _chromeExecutable();
  if (chrome == null) return null;
  final Directory profile = Directory.systemTemp.createTempSync(
    'ljy-chrome-fetch-',
  );
  Process? process;
  try {
    process = await Process.start(chrome, <String>[
      '--headless=new',
      '--disable-gpu',
      '--no-first-run',
      '--no-default-browser-check',
      '--mute-audio',
      '--hide-scrollbars',
      '--window-size=430,932',
      if (userAgent.isNotEmpty) '--user-agent=$userAgent',
      '--user-data-dir=${profile.path}',
      '--virtual-time-budget=6000',
      '--dump-dom',
      target.toString(),
    ]);
    final BytesBuilder out = BytesBuilder(copy: false);
    final Future<void> outDone = process.stdout.listen(out.add).asFuture<void>();
    final Future<void> errDone = process.stderr.drain<void>();
    final int code = await process.exitCode.timeout(
      const Duration(seconds: 32),
      onTimeout: () {
        unawaited(_killProcessTree(process!));
        return -1;
      },
    );
    await outDone.catchError((Object _) {});
    await errDone.catchError((Object _) {});
    final String html = utf8.decode(out.takeBytes(), allowMalformed: true);
    if (code == 0 && html.trim().isNotEmpty) return html;
    return null;
  } on Object {
    return null;
  } finally {
    if (process != null) unawaited(_killProcessTree(process));
    _cleanupProfile(profile);
  }
}

Future<void> _handleResolve(HttpRequest request, HttpResponse response) async {
  final String raw = request.uri.queryParameters['url'] ?? '';
  final Uri? target = Uri.tryParse(raw);
  if (target == null ||
      (target.scheme != 'http' && target.scheme != 'https') ||
      target.host.isEmpty) {
    response.statusCode = HttpStatus.badRequest;
    response.headers.set('content-type', 'application/json; charset=utf-8');
    response.write(jsonEncode(<String, Object?>{'urls': <String>[]}));
    await response.close();
    return;
  }
  final String key = target.toString();
  final Map<String, Object?>? cached = _cacheGet(_resolveCache, key);
  if (cached != null) {
    stdout.writeln('[live-proxy] resolve ${target.host} 命中缓存');
    await _writeResolve(response, cached);
    return;
  }
  Future<Map<String, Object?>>? pending = _resolveInflight[key];
  if (pending == null) {
    pending = _resolveMediaWithChrome(target).whenComplete(() {
      _resolveInflight.remove(key);
    });
    _resolveInflight[key] = pending;
  }
  final Map<String, Object?> result = await pending;
  if (result['error'] == null) _cachePut(_resolveCache, key, result);
  await _writeResolve(response, result);
}

Future<void> _writeResolve(
  HttpResponse response,
  Map<String, Object?> result,
) async {
  response.statusCode = HttpStatus.ok;
  response.headers.set('content-type', 'application/json; charset=utf-8');
  response.headers.set('Cache-Control', 'no-store');
  response.write(jsonEncode(result));
  await response.close();
}

/// 用无头浏览器打开播放页，通过 DevTools 协议监听网络，收集真实媒体地址。
Future<Map<String, Object?>> _resolveMediaWithChrome(Uri target) async {
  final String? chrome = _chromeExecutable();
  if (chrome == null) {
    return <String, Object?>{
      'urls': <String>[],
      'error': '未找到 Chrome 或 Edge，无法解析网页播放地址',
    };
  }
  final Directory profile = Directory.systemTemp.createTempSync(
    'ljy-chrome-resolve-',
  );
  Process? process;
  WebSocket? socket;
  try {
    process = await Process.start(chrome, <String>[
      '--headless=new',
      '--disable-gpu',
      '--no-first-run',
      '--no-default-browser-check',
      '--mute-audio',
      '--autoplay-policy=no-user-gesture-required',
      '--remote-debugging-port=0',
      '--window-size=412,915',
      '--user-data-dir=${profile.path}',
      'about:blank',
    ]);
    unawaited(process.stdout.drain<void>().catchError((Object _) {}));
    unawaited(process.stderr.drain<void>().catchError((Object _) {}));
    final int? port = await _waitDevtoolsPort(
      profile,
      const Duration(seconds: 12),
    );
    if (port == null) {
      return <String, Object?>{'urls': <String>[], 'error': '浏览器启动超时'};
    }
    final String? wsUrl = await _findPageTarget(port);
    if (wsUrl == null) {
      return <String, Object?>{'urls': <String>[], 'error': '未找到浏览器调试连接'};
    }
    socket = await WebSocket.connect(wsUrl);
    final List<String> captured = <String>[];
    final String targetHost = target.host.toLowerCase();
    final Completer<void> done = Completer<void>();
    Timer? finishTimer;
    void scheduleFinish(Duration delay) {
      finishTimer?.cancel();
      finishTimer = Timer(delay, () {
        if (!done.isCompleted) done.complete();
      });
    }

    void finish() {
      if (!done.isCompleted) done.complete();
    }

    final StreamSubscription<dynamic> subscription = socket.listen(
      (dynamic data) {
        if (data is! String) return;
        try {
          final Object? decoded = jsonDecode(data);
          if (decoded is! Map) return;
          final String method = decoded['method']?.toString() ?? '';
          if (method == 'Page.frameNavigated') {
            final Object? params = decoded['params'];
            final Object? frame = params is Map ? params['frame'] : null;
            if (frame is Map && frame['parentId'] == null) {
              final String frameHost =
                  Uri.tryParse(frame['url']?.toString() ?? '')
                      ?.host
                      .toLowerCase() ??
                  '';
              // 页面被导航到第三方门户且迟迟没有媒体请求，提前结束等待（避免白等 25 秒）。
              if (frameHost.isNotEmpty &&
                  !_sameSiteHost(frameHost, targetHost) &&
                  captured.isEmpty) {
                scheduleFinish(const Duration(seconds: 4));
              }
            }
            return;
          }
          if (method != 'Network.requestWillBeSent' &&
              method != 'Network.responseReceived') {
            return;
          }
          final Object? params = decoded['params'];
          if (params is! Map) return;
          String? url;
          final Object? request = params['request'];
          if (request is Map && request['url'] is String) {
            url = request['url'] as String;
          }
          final Object? responseObj = params['response'];
          if (url == null && responseObj is Map && responseObj['url'] is String) {
            url = responseObj['url'] as String;
          }
          if (url == null) return;
          final String? media = _extractMediaUrl(url);
          if (media == null) return;
          if (captured.contains(media)) return;
          captured.add(media);
          // 命中首条后稍等，收集同一播放器的其余候选地址。
          scheduleFinish(const Duration(seconds: 2));
        } on Object {
          // 忽略无法解析的协议消息。
        }
      },
      onDone: finish,
      onError: (Object _) => finish(),
    );
    socket.add(jsonEncode(<String, Object?>{'id': 1, 'method': 'Network.enable'}));
    socket.add(jsonEncode(<String, Object?>{'id': 2, 'method': 'Page.enable'}));
    socket.add(
      jsonEncode(<String, Object?>{
        'id': 3,
        'method': 'Page.navigate',
        'params': <String, Object?>{'url': target.toString()},
      }),
    );
    await done.future.timeout(
      const Duration(seconds: 25),
      onTimeout: () {},
    );
    finishTimer?.cancel();
    await subscription.cancel();
    stdout.writeln(
      '[live-proxy] resolve ${target.host} → ${captured.length} 条媒体地址',
    );
    return <String, Object?>{'urls': captured};
  } on Object catch (error) {
    return <String, Object?>{
      'urls': <String>[],
      'error': '解析失败：$error',
    };
  } finally {
    if (process != null) await _killProcessTree(process);
    // 取消监听后再 close，握手响应无人处理可能一直挂起，必须加超时兜底。
    try {
      await socket?.close().timeout(const Duration(seconds: 2));
    } on Object {
      // 忽略关闭异常。
    }
    _cleanupProfile(profile);
  }
}

/// 判断两个主机是否同站（例如 jytv01.com 与 m.jytv01.com），同站重定向不提前结束等待。
bool _sameSiteHost(String a, String b) {
  if (a == b) return true;
  return a.endsWith('.$b') || b.endsWith('.$a');
}

/// 从请求地址中提取媒体地址：直接后缀匹配，或内嵌播放器把 m3u8/flv 放在 query 的 url 参数里。
String? _extractMediaUrl(String url) {
  if (_mediaUrlPattern.hasMatch(url)) return url;
  final int queryIndex = url.indexOf('?');
  if (queryIndex < 0) return null;
  final String query = url.substring(queryIndex + 1);
  for (final String pair in query.split('&')) {
    final int eq = pair.indexOf('=');
    if (eq <= 0) continue;
    if (pair.substring(0, eq).toLowerCase() != 'url') continue;
    String value;
    try {
      value = Uri.decodeQueryComponent(pair.substring(eq + 1));
    } on Object {
      continue;
    }
    if (!value.startsWith('http://') && !value.startsWith('https://')) {
      continue;
    }
    if (_mediaUrlPattern.hasMatch(value)) return value;
  }
  return null;
}

Future<int?> _waitDevtoolsPort(Directory profile, Duration timeout) async {
  final File file = File(
    '${profile.path}${Platform.pathSeparator}DevToolsActivePort',
  );
  final DateTime deadline = DateTime.now().add(timeout);
  while (DateTime.now().isBefore(deadline)) {
    if (file.existsSync()) {
      try {
        final List<String> lines = file.readAsLinesSync();
        if (lines.isNotEmpty) {
          final int? port = int.tryParse(lines.first.trim());
          if (port != null && port > 0) return port;
        }
      } on Object {
        // 文件可能尚未写完，稍后重试。
      }
    }
    await Future<void>.delayed(const Duration(milliseconds: 120));
  }
  return null;
}

Future<String?> _findPageTarget(int port) async {
  final HttpClient client = HttpClient()
    ..connectionTimeout = const Duration(seconds: 5);
  try {
    final DateTime deadline = DateTime.now().add(const Duration(seconds: 6));
    while (DateTime.now().isBefore(deadline)) {
      try {
        final HttpClientRequest request = await client.getUrl(
          Uri.parse('http://127.0.0.1:$port/json/list'),
        );
        final HttpClientResponse response = await request.close();
        final String body = await response.transform(utf8.decoder).join();
        final Object? decoded = jsonDecode(body);
        if (decoded is List) {
          for (final Object? item in decoded) {
            if (item is Map &&
                item['type'] == 'page' &&
                item['webSocketDebuggerUrl'] is String) {
              return item['webSocketDebuggerUrl'] as String;
            }
          }
        }
      } on Object {
        // 调试端口尚未就绪，重试。
      }
      await Future<void>.delayed(const Duration(milliseconds: 200));
    }
  } finally {
    client.close(force: true);
  }
  return null;
}
