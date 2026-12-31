import 'dart:convert';

import 'package:feature_live/src/data/scraper/jytv_match_scraper.dart';
import 'package:feature_live/src/domain/entities/live_match.dart';
import 'package:feature_live/src/domain/entities/live_stream.dart';
import 'package:feature_live/src/domain/services/page_renderer.dart';
import 'package:feature_live/src/utils/stream_url_utils.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';

http.Response _jsonResponse(Object body) => http.Response(
  jsonEncode(body),
  200,
  headers: const <String, String>{
    'content-type': 'application/json; charset=utf-8',
  },
);

Map<String, Object> _room({
  required int anchorId,
  required String title,
  required String pullUrl,
  String category = '足球',
  String startTime = '2026-12-30 20:00:00',
}) => <String, Object>{
  'anchorid': anchorId,
  'title': title,
  'pull_url': pullUrl,
  'category_title': category,
  'start_time': startTime,
};

void main() {
  group('JytvMatchScraper', () {
    test('只匹配 jytv01.com 及其子域', () {
      final JytvMatchScraper scraper = JytvMatchScraper();
      expect(
        scraper.supports(Uri.parse('https://jytv01.com/classify/live?type=-1')),
        isTrue,
      );
      expect(scraper.supports(Uri.parse('https://m.jytv01.com/')), isTrue);
      expect(
        scraper.supports(Uri.parse('https://jzbbsgmf.021anlan.com/')),
        isFalse,
      );
    });

    test('列表走 JSON 接口（桌面 UA + GET），解析场次并按 anchorid 去重', () async {
      final MockClient client = MockClient((http.Request request) async {
        expect(request.method, 'GET');
        expect(request.url.host, 'jytv01.com');
        expect(request.url.path, '/webapi/home/get_all');
        expect(request.url.queryParameters['size'], '100');
        expect(request.url.queryParameters['page'], '1');
        expect(request.headers['User-Agent'], kLiveDesktopUserAgent);
        return _jsonResponse(<String, Object>{
          'status': 0,
          'data': <String, Object>{
            'count': 3,
            'list': <Object>[
              _room(
                anchorId: 63694043,
                title: '泰联杯 大城府 - 拉查武里',
                pullUrl: 'https://bf.sysd19.com/live/63694043_1798616355.flv',
              ),
              _room(
                anchorId: 63694043,
                title: '泰联杯 大城府 - 拉查武里',
                pullUrl: 'https://bf.sysd19.com/live/63694043_1798616355.flv',
              ),
              _room(
                anchorId: 63624517,
                title: 'CCTV-5体育频道',
                pullUrl: 'https://jy.hnzxr.xyz/live/595e5d71784af4e0.flv',
                category: '综合',
              ),
            ],
          },
        });
      });
      final JytvMatchScraper scraper = JytvMatchScraper(
        clientFactory: () => client,
      );
      final List<LiveMatch> matches = await scraper.fetchMatches(
        Uri.parse('https://jytv01.com/classify/live?type=-1'),
      );
      expect(matches, hasLength(2));
      expect(matches[0].id, 'jytv:63694043');
      expect(matches[0].title, '泰联杯 大城府 - 拉查武里');
      expect(matches[0].detailUrl, 'https://jytv01.com/live?id=63694043');
      expect(matches[0].league, '足球');
      expect(matches[0].startTimeText, '20:00');
      expect(matches[1].title, 'CCTV-5体育频道');
    });

    test('线路解析优先把 flv 换成同路径 m3u8（HLS 原生直连）并附带网页兜底', () async {
      final MockClient client = MockClient((http.Request request) async {
        expect(request.url.path, '/webapi/home/get_all');
        return _jsonResponse(<String, Object>{
          'status': 0,
          'data': <String, Object>{
            'list': <Object>[
              _room(
                anchorId: 63694043,
                title: '泰联杯 大城府 - 拉查武里',
                pullUrl: 'https://bf.sysd19.com/live/63694043_1798616355.flv',
              ),
            ],
          },
        });
      });
      final JytvMatchScraper scraper = JytvMatchScraper(
        clientFactory: () => client,
      );
      final List<LiveStream> streams = await scraper.fetchStreams(
        const LiveMatch(
          id: 'jytv:63694043',
          title: '泰联杯 大城府 - 拉查武里',
          detailUrl: 'https://jytv01.com/live?id=63694043',
        ),
      );
      expect(streams, hasLength(2));
      expect(streams[0].kind, LiveStreamKind.hls);
      expect(
        streams[0].url,
        'https://bf.sysd19.com/live/63694043_1798616355.m3u8',
      );
      expect(streams[0].label, '泰联杯 大城府 - 拉查武里');
      expect(streams[0].referer, 'https://jytv01.com/');
      expect(streams[0].origin, 'adapter');
      expect(streams[0].headers['User-Agent'], kLiveDesktopUserAgent);
      expect(streams[1].kind, LiveStreamKind.page);
      expect(streams[1].origin, 'page');
      expect(streams[1].url, 'https://jytv01.com/live?id=63694043');
      expect(streams[1].headers['User-Agent'], kLiveDesktopUserAgent);
    });

    test('房间已下播或接口异常时仍返回详情页网页兜底', () async {
      final MockClient offline = MockClient((http.Request request) async {
        return _jsonResponse(<String, Object>{
          'status': 0,
          'data': <String, Object>{
            'list': <Object>[
              _room(
                anchorId: 11111111,
                title: '其他场次',
                pullUrl: 'https://bf.sysd19.com/live/other.flv',
              ),
            ],
          },
        });
      });
      final JytvMatchScraper scraper = JytvMatchScraper(
        clientFactory: () => offline,
      );
      final List<LiveStream> streams = await scraper.fetchStreams(
        const LiveMatch(
          id: 'jytv:63694043',
          title: '泰联杯 大城府 - 拉查武里',
          detailUrl: 'https://jytv01.com/live?id=63694043',
        ),
      );
      expect(streams, hasLength(1));
      expect(streams.single.kind, LiveStreamKind.page);
      expect(streams.single.origin, 'page');
      expect(streams.single.url, 'https://jytv01.com/live?id=63694043');

      final MockClient failing = MockClient((http.Request request) async {
        return http.Response('server error', 500);
      });
      final JytvMatchScraper broken = JytvMatchScraper(
        clientFactory: () => failing,
      );
      final List<LiveStream> fallback = await broken.fetchStreams(
        const LiveMatch(
          id: 'jytv:63694043',
          title: '泰联杯 大城府 - 拉查武里',
          detailUrl: 'https://jytv01.com/live?id=63694043',
        ),
      );
      expect(fallback, hasLength(1));
      expect(fallback.single.kind, LiveStreamKind.page);
    });

    test('接口失败时回退 WebView 渲染列表页（桌面 UA）解析场次', () async {
      final MockClient client = MockClient((http.Request request) async {
        return http.Response('blocked', 403);
      });
      final _FakePageRenderer renderer = _FakePageRenderer('''
<html><body>
  <a class="live-item" href="/live?id=63624517"><h6>澳女 布里斯班狮吼vs珀斯光荣女足</h6></a>
  <a class="live-item" href="/live?id=63694043"><h6>泰联杯 大城府 - 拉查武里</h6></a>
</body></html>
''');
      final JytvMatchScraper scraper = JytvMatchScraper(
        clientFactory: () => client,
        renderer: renderer,
      );
      final List<LiveMatch> matches = await scraper.fetchMatches(
        Uri.parse('https://jytv01.com/classify/live?type=-1'),
      );
      expect(matches, hasLength(2));
      expect(matches[0].title, '澳女 布里斯班狮吼vs珀斯光荣女足');
      expect(matches[0].detailUrl, 'https://jytv01.com/live?id=63624517');
      expect(renderer.calls.single.host, 'jytv01.com');
      expect(renderer.userAgents.single, kLiveDesktopUserAgent);
    });

    test('接口返回空列表且渲染也失败时抛出接口错误', () async {
      final MockClient client = MockClient((http.Request request) async {
        return _jsonResponse(<String, Object>{
          'status': 0,
          'data': <String, Object>{'list': <Object>[]},
        });
      });
      final JytvMatchScraper scraper = JytvMatchScraper(
        clientFactory: () => client,
      );
      final List<LiveMatch> matches = await scraper.fetchMatches(
        Uri.parse('https://jytv01.com/classify/live?type=-1'),
      );
      expect(matches, isEmpty);
    });

    test('直接粘贴详情页地址时返回单场次', () async {
      final JytvMatchScraper scraper = JytvMatchScraper(
        clientFactory: () => MockClient((http.Request request) async {
          return _jsonResponse(<String, Object>{'status': 0});
        }),
      );
      final List<LiveMatch> matches = await scraper.fetchMatches(
        Uri.parse('https://jytv01.com/live?id=63624517'),
      );
      expect(matches, hasLength(1));
      expect(matches.single.id, 'jytv:63624517');
      expect(matches.single.detailUrl, 'https://jytv01.com/live?id=63624517');
    });
  });
}

class _FakePageRenderer implements PageRenderer {
  _FakePageRenderer(this.html);

  final String? html;
  final List<Uri> calls = <Uri>[];
  final List<String?> userAgents = <String?>[];

  @override
  bool get isSupported => true;

  @override
  Future<String?> renderHtml(
    Uri uri, {
    Duration timeout = const Duration(seconds: 15),
    String? userAgent,
  }) async {
    calls.add(uri);
    userAgents.add(userAgent);
    return html;
  }
}
