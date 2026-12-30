import 'package:feature_live/src/data/scraper/generic_match_scraper.dart';
import 'package:feature_live/src/domain/entities/live_match.dart';
import 'package:feature_live/src/domain/entities/live_stream.dart';
import 'package:feature_live/src/domain/services/page_renderer.dart';
import 'package:feature_live/src/utils/stream_url_utils.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';

const String _listHtml = '''
<html><head><title>NBA直播</title></head><body>
  <nav><a href="/about">关于我们</a><a href="javascript:void(0)">NBA直播</a></nav>
  <ul>
    <li><a href="/match/1">湖人 VS 勇士 12月28日 09:30</a></li>
    <li><a href="/match/2">凯尔特人 vs 热火 10:00</a></li>
    <li><a href="#top">回到顶部</a></li>
  </ul>
</body></html>
''';

const String _detailHtml = r'''
<html><head><title>湖人 VS 勇士</title></head><body>
  <script>
    var player = {"url":"https:\/\/cdn.example.com\/live\/1.m3u8?token=1\u0026sign=2"};
  </script>
</body></html>
''';

const String _iframeDetailHtml = '''
<html><head><title>内嵌线路</title></head><body>
  <iframe src="/frame/1"></iframe>
</body></html>
''';

const String _frameHtml = r'''
<html><body>
  <video><source src="https://cdn.example.com/frame/index.m3u8" type="application/x-mpegURL"></video>
</body></html>
''';

/// 聚合站页面多为 UTF-8 中文，MockClient 需显式声明编码。
http.Response _htmlResponse(String html) => http.Response(
  html,
  200,
  headers: const <String, String>{'content-type': 'text/html; charset=utf-8'},
);

void main() {
  group('GenericMatchScraper.fetchMatches', () {
    test('从列表页启发式提取场次', () async {
      final MockClient client = MockClient((http.Request request) async {
        expect(request.url.path, '/matches');
        return _htmlResponse(_listHtml);
      });
      final GenericMatchScraper scraper = GenericMatchScraper(
        clientFactory: () => client,
      );
      final List<LiveMatch> matches = await scraper.fetchMatches(
        Uri.parse('https://agg.example.com/matches'),
      );
      expect(matches, hasLength(2));
      expect(matches[0].title, '湖人 VS 勇士 12月28日 09:30');
      expect(matches[0].detailUrl, 'https://agg.example.com/match/1');
      expect(matches[0].startTimeText, '12月28日09:30');
      expect(matches[0].origin, 'agg.example.com');
      expect(matches[1].title, '凯尔特人 vs 热火 10:00');
      expect(matches[1].startTimeText, '10:00');
    });

    test('直接粘贴详情页时返回单场次', () async {
      final MockClient client = MockClient((http.Request request) async {
        return _htmlResponse(_detailHtml);
      });
      final GenericMatchScraper scraper = GenericMatchScraper(
        clientFactory: () => client,
      );
      final List<LiveMatch> matches = await scraper.fetchMatches(
        Uri.parse('https://agg.example.com/match/1'),
      );
      expect(matches, hasLength(1));
      expect(matches.single.title, '湖人 VS 勇士');
      expect(matches.single.detailUrl, 'https://agg.example.com/match/1');
    });

    test('页面请求失败抛出可读异常', () async {
      final MockClient client = MockClient((http.Request request) async {
        return http.Response('not found', 404);
      });
      final GenericMatchScraper scraper = GenericMatchScraper(
        clientFactory: () => client,
      );
      await expectLater(
        scraper.fetchMatches(Uri.parse('https://agg.example.com/matches')),
        throwsA(
          predicate((Object error) => error.toString().contains('404')),
        ),
      );
    });
  });

  group('GenericMatchScraper.fetchStreams', () {
    test('解析详情页内被转义的 m3u8 并携带 Referer', () async {
      final MockClient client = MockClient((http.Request request) async {
        return _htmlResponse(_detailHtml);
      });
      final GenericMatchScraper scraper = GenericMatchScraper(
        clientFactory: () => client,
      );
      final List<LiveStream> streams = await scraper.fetchStreams(
        const LiveMatch(
          id: 'm1',
          title: '湖人 VS 勇士',
          detailUrl: 'https://agg.example.com/match/1',
        ),
      );
      expect(streams, hasLength(1));
      expect(streams.single.url, 'https://cdn.example.com/live/1.m3u8?token=1&sign=2');
      expect(streams.single.kind, LiveStreamKind.hls);
      expect(streams.single.referer, 'https://agg.example.com/match/1');
      expect(streams.single.origin, 'adapter');
    });

    test('详情页无直链时进入一层内嵌页解析', () async {
      final MockClient client = MockClient((http.Request request) async {
        if (request.url.path == '/frame/1') {
          return _htmlResponse(_frameHtml);
        }
        return _htmlResponse(_iframeDetailHtml);
      });
      final GenericMatchScraper scraper = GenericMatchScraper(
        clientFactory: () => client,
      );
      final List<LiveStream> streams = await scraper.fetchStreams(
        const LiveMatch(
          id: 'm2',
          title: '内嵌线路',
          detailUrl: 'https://agg.example.com/match/2',
        ),
      );
      expect(streams, hasLength(1));
      expect(streams.single.url, 'https://cdn.example.com/frame/index.m3u8');
      expect(streams.single.referer, 'https://agg.example.com/frame/1');
    });
  });

  group('聚合站专项解析', () {
    const String jrsListHtml = '''
<html><body><ul class="match_list">
  <li class="match-item">
    <dt class="info_left"><span class="time">12-29 08:00</span>
      <span class="league"><a href="/zhibo/nba/" title="NBA">NBA</a></span></dt>
    <dl class="info_center">
      <dt class="home"><span class="text"><a href="/lanqiu/b3931900.html" title="猛龙">猛龙</a></span></dt>
      <dt class="away"><span class="text"><a href="/lanqiu/b3931900.html" title="鹈鹕">鹈鹕</a></span></dt>
    </dl>
    <dt class="info_right"><a href="/lanqiu/b3931900.html" alt="猛龙 VS 鹈鹕 比赛直播">即将开始</a></dt>
  </li>
</ul></body></html>
''';

    const String jsonLdHtml = r'''
<html><body>
  <script type="application/ld+json">
  {"@type":"ItemList","itemListElement":[
    {"@type":"ListItem","position":1,"item":{
      "@type":"SportsEvent","name":"【NBA】休斯顿火箭 VS 俄克拉荷马城雷霆",
      "startDate":"2026-12-28T04:30:00+08:00",
      "url":"https://www.8d6.net/NBA/2/1-3931897.html"}}
  ]}
  </script>
</body></html>
''';

    const String jrsDetailHtml = '''
<html><body>
  <h1>猛龙</h1><h1>鹈鹕</h1>
  <div id="zhibo_btn" content="3931900" siteGroupId="442"
       siteGroupSignalDomain="1" signalDomain="cGxheS5leGFtcGxlLmNvbQ=="
       siteId="78156" sportId="2">
    <a class="redirectLink" data-id="99">jrs直播</a>
    <a class="redirectLink" data-id="100">绿色直播</a>
  </div>
</body></html>
''';

    test('解析 JRS 风格对阵卡片', () {
      final List<LiveMatch> matches = GenericMatchScraper.parseMatches(
        jrsListHtml,
        Uri.parse('https://wulou.example.com/Live-video/NBA/'),
      );
      expect(matches, hasLength(1));
      final LiveMatch match = matches.single;
      expect(match.title, '猛龙 VS 鹈鹕');
      expect(match.detailUrl, 'https://wulou.example.com/lanqiu/b3931900.html');
      expect(match.startTimeText, '12-29 08:00');
      expect(match.league, 'NBA');
      expect(match.statusText, '即将开始');
    });

    test('解析 JSON-LD 场次列表', () {
      final List<LiveMatch> matches = GenericMatchScraper.parseMatches(
        jsonLdHtml,
        Uri.parse('https://www.8d6.net/NBA/2/1'),
      );
      expect(matches, hasLength(1));
      expect(matches.single.title, '【NBA】休斯顿火箭 VS 俄克拉荷马城雷霆');
      expect(matches.single.startTimeText, '12-28 04:30');
      expect(matches.single.detailUrl, 'https://www.8d6.net/NBA/2/1-3931897.html');
    });

    test('JRS 详情页二次解析出多条网页型线路', () async {
      final MockClient client = MockClient((http.Request request) async {
        if (request.url.host == 'play.example.com') {
          expect(request.url.path, contains('/videoProduct/do/id/'));
          final bool first = request.url.path.contains('/99_');
          return _htmlResponse(
            "<script>let redirectUrl = 'ef45.rpudw.example/#/player?id=${first ? '3931900' : '3931901'}';</script>",
          );
        }
        return _htmlResponse(jrsDetailHtml);
      });
      final GenericMatchScraper scraper = GenericMatchScraper(
        clientFactory: () => client,
      );
      final List<LiveStream> streams = await scraper.fetchStreams(
        const LiveMatch(
          id: 'jrs1',
          title: '猛龙 VS 鹈鹕',
          detailUrl: 'https://wulou.example.com/lanqiu/b3931900.html',
        ),
      );
      expect(streams, hasLength(2));
      expect(streams[0].kind, LiveStreamKind.page);
      expect(streams[0].label, 'jrs直播');
      expect(streams[0].url, 'https://ef45.rpudw.example/#/player?id=3931900');
      expect(streams[1].label, '绿色直播');
    });

    test('JRS 多条线路解析到同一播放页时去重', () async {
      final MockClient client = MockClient((http.Request request) async {
        if (request.url.host == 'play.example.com') {
          return _htmlResponse(
            "<script>let redirectUrl = 'ef45.rpudw.example/#/player?id=3931900';</script>",
          );
        }
        return _htmlResponse(jrsDetailHtml);
      });
      final GenericMatchScraper scraper = GenericMatchScraper(
        clientFactory: () => client,
      );
      final List<LiveStream> streams = await scraper.fetchStreams(
        const LiveMatch(
          id: 'jrs1',
          title: '猛龙 VS 鹈鹕',
          detailUrl: 'https://wulou.example.com/lanqiu/b3931900.html',
        ),
      );
      expect(streams, hasLength(1));
      expect(streams.single.label, 'jrs直播');
    });

    test('JRS 跳转到劲球直播 hxrvy 时携带桌面 UA（移动 UA 只展示聊天室）', () async {
      final MockClient client = MockClient((http.Request request) async {
        if (request.url.host == 'play.example.com') {
          return _htmlResponse(
            "<script>let redirectUrl = 'ef45.hxrvy.com/#/player?id=3931900&matchType=2';</script>",
          );
        }
        return _htmlResponse(jrsDetailHtml);
      });
      final GenericMatchScraper scraper = GenericMatchScraper(
        clientFactory: () => client,
      );
      final List<LiveStream> streams = await scraper.fetchStreams(
        const LiveMatch(
          id: 'jrs3',
          title: '猛龙 VS 鹈鹕',
          detailUrl: 'https://wulou-live-migu.com/lanqiu/b3931900.html',
        ),
      );
      expect(streams, hasLength(1));
      expect(streams[0].kind, LiveStreamKind.page);
      expect(streams[0].url, contains('hxrvy.com'));
      expect(streams[0].headers['User-Agent'], kLiveDesktopUserAgent);
    });

    test('JRS 线路接口直接返回 JSON 媒体地址时识别为直链', () async {
      final MockClient client = MockClient((http.Request request) async {
        if (request.url.host == 'play.example.com') {
          return http.Response(
            '{"data":{"url":"https://cdn.example.com/jrs/live.m3u8"}}',
            200,
            headers: const <String, String>{
              'content-type': 'application/json; charset=utf-8',
            },
          );
        }
        return _htmlResponse(jrsDetailHtml);
      });
      final GenericMatchScraper scraper = GenericMatchScraper(
        clientFactory: () => client,
      );
      final List<LiveStream> streams = await scraper.fetchStreams(
        const LiveMatch(
          id: 'jrs2',
          title: '猛龙 VS 鹈鹕',
          detailUrl: 'https://wulou.example.com/lanqiu/b3931900.html',
        ),
      );
      expect(streams, hasLength(1));
      expect(streams[0].kind, LiveStreamKind.hls);
      expect(streams[0].url, 'https://cdn.example.com/jrs/live.m3u8');
    });
  });

  group('多站点专项解析', () {
    const String gyfListHtml = '''
<html><body>
  <div class="live-list-hot">
    <div class="live-item-hot swiper-slide">
      <div class="live-time-hot">12-29 08:30</div>
      <a class="live-match one-line" href="/lanqiu/nba/">NBA</a>
      <div class="one-line live-team live-team-h">多伦多猛龙</div>
      <div class="one-line live-team live-team-a">新奥尔良鹈鹕</div>
      <a class="live-see" href="/lanqiuzhibo/123886.html"><span>直播中</span></a>
    </div>
  </div>
  <div class="live-list">
    <div class="live-item active">
      <div class="live-time">12-29 09:00</div>
      <a class="live-match one-line" href="/lanqiu/nba/">NBA</a>
      <div class="one-line live-team live-team-h">波士顿凯尔特人</div>
      <div class="one-line live-team live-team-a">克里夫兰骑士</div>
      <a class="live-see" href="/lanqiuzhibo/123887.html"><span>直播中</span></a>
    </div>
  </div>
</body></html>
''';

    const String gyfDetailHtml = '''
<html><body>
  <div class="livelivelive down-site" data-id="123886">
    <a href="/play/123886_1.html">高清直播</a>
    <a href="/play/123886_2.html">咪咕体育</a>
  </div>
</body></html>
''';

    const String jytvListHtml = '''
<html><body>
  <a class="live-item" href="/live?id=63740834">
    <h6>NBA 鹈鹕-猛龙</h6>
    <p class="name">宙斯解说</p>
    <p class="pop">1.2万</p>
  </a>
</body></html>
''';

    const String jytvDetailHtml = '''
<html><head><title>鲸鱼直播</title></head><body>
  <div class="live-detail"><div class="dplayer-video-wrap"><video class="dplayer-video"></video></div></div>
</body></html>
''';

    const String advsDetailHtml = r'''
<html><body>
<script>
  var path,PARAM="2-1-3931897",ADVS={signal:[{name:"线路1",trace:"trace-a",img:""},{name:"线路2",trace:"trace-b",img:""}]};
</script>
</body></html>
''';

    test('解析 guangyuanfurnace 主客队卡片（含热门区与普通区去重）', () {
      final List<LiveMatch> matches = GenericMatchScraper.parseMatches(
        gyfListHtml,
        Uri.parse('http://guangyuanfurnace.com/'),
      );
      expect(matches, hasLength(2));
      expect(matches[0].title, '多伦多猛龙 VS 新奥尔良鹈鹕');
      expect(matches[0].detailUrl, 'http://guangyuanfurnace.com/lanqiuzhibo/123886.html');
      expect(matches[0].startTimeText, '12-29 08:30');
      expect(matches[0].league, 'NBA');
      expect(matches[1].title, '波士顿凯尔特人 VS 克里夫兰骑士');
    });

    test('解析 guangyuanfurnace 详情页播放页链接', () async {
      final MockClient client = MockClient((http.Request request) async {
        return _htmlResponse(gyfDetailHtml);
      });
      final GenericMatchScraper scraper = GenericMatchScraper(
        clientFactory: () => client,
      );
      final List<LiveStream> streams = await scraper.fetchStreams(
        const LiveMatch(
          id: 'gyf1',
          title: '猛龙 VS 鹈鹕',
          detailUrl: 'http://guangyuanfurnace.com/lanqiuzhibo/123886.html',
        ),
      );
      expect(streams, hasLength(2));
      expect(streams[0].kind, LiveStreamKind.page);
      expect(streams[0].label, '高清直播');
      expect(streams[0].url, 'http://guangyuanfurnace.com/play/123886_1.html');
      expect(streams[1].label, '咪咕体育');
    });

    test('guangyuanfurnace 播放页为第三方首页跳转壳时标记为纯网页兜底', () async {
      final MockClient client = MockClient((http.Request request) async {
        if (request.url.path.startsWith('/play/')) {
          return _htmlResponse(
            "<html><script>window.location.href = 'https://crq1.czbtg5qd.com/';</script></html>",
          );
        }
        return _htmlResponse(gyfDetailHtml);
      });
      final GenericMatchScraper scraper = GenericMatchScraper(
        clientFactory: () => client,
      );
      final List<LiveStream> streams = await scraper.fetchStreams(
        const LiveMatch(
          id: 'gyf1',
          title: '猛龙 VS 鹈鹕',
          detailUrl: 'http://guangyuanfurnace.com/lanqiuzhibo/123886.html',
        ),
      );
      expect(streams, hasLength(1));
      expect(streams.single.url, 'https://crq1.czbtg5qd.com/');
      expect(streams.single.origin, 'page');
      expect(streams.single.label, '高清直播');
    });

    test('解析 jytv01 的 a.live-item 卡片与连字符对阵标题', () {
      final List<LiveMatch> matches = GenericMatchScraper.parseMatches(
        jytvListHtml,
        Uri.parse('https://jytv01.com/classify/live?type=-1'),
      );
      expect(matches, hasLength(1));
      expect(matches.single.title, 'NBA 鹈鹕-猛龙');
      expect(matches.single.detailUrl, 'https://jytv01.com/live?id=63740834');
      expect(matches.single.statusText, '1.2万');
    });

    test('直接粘贴 jytv01 详情页时识别为单场次', () async {
      final MockClient client = MockClient((http.Request request) async {
        return _htmlResponse(jytvDetailHtml);
      });
      final GenericMatchScraper scraper = GenericMatchScraper(
        clientFactory: () => client,
      );
      final List<LiveMatch> matches = await scraper.fetchMatches(
        Uri.parse('https://jytv01.com/live?id=63740834'),
      );
      expect(matches, hasLength(1));
      expect(matches.single.detailUrl, 'https://jytv01.com/live?id=63740834');
    });

    test('解析 8d6 详情页 ADVS.signal 生成网页线路', () async {
      final MockClient client = MockClient((http.Request request) async {
        return _htmlResponse(advsDetailHtml);
      });
      final GenericMatchScraper scraper = GenericMatchScraper(
        clientFactory: () => client,
      );
      final List<LiveStream> streams = await scraper.fetchStreams(
        const LiveMatch(
          id: 'advs1',
          title: '火箭 VS 雷霆',
          detailUrl: 'https://www.8d6.net/NBA/2/1-3931897.html',
        ),
      );
      expect(streams, hasLength(2));
      expect(streams[0].kind, LiveStreamKind.page);
      expect(streams[0].label, '线路1');
      expect(streams[0].url, contains('/adv/signals.html?trace=trace-a&pos=signal0&param=2-1-3931897'));
      expect(streams[1].label, '线路2');
    });

    const String gyfLiveItem1Html = '''
<html><body>
  <div class="live-list">
    <div class="live-item1">
      <div class="live-time">12-30 09:00</div>
      <a class="live-match one-line" href="/lanqiu/NBA/">NBA</a>
      <div class="one-line live-team live-team-h">达拉斯独行侠</div>
      <div class="one-line live-team live-team-a">迈阿密热火</div>
      <a class="live-see" href="/lanqiuzhibo/123978.html"><span>直播中</span></a>
    </div>
  </div>
</body></html>
''';

    test('解析 guangyuanfurnace 新版 live-item1 卡片', () {
      final List<LiveMatch> matches = GenericMatchScraper.parseMatches(
        gyfLiveItem1Html,
        Uri.parse('http://guangyuanfurnace.com/lanqiu/NBA/'),
      );
      expect(matches, hasLength(1));
      expect(matches.single.title, '达拉斯独行侠 VS 迈阿密热火');
      expect(matches.single.detailUrl, 'http://guangyuanfurnace.com/lanqiuzhibo/123978.html');
      expect(matches.single.startTimeText, '12-30 09:00');
    });

    test('直连被重置时用 WebView 渲染兜底（jytv01 移动端）', () async {
      final MockClient client = MockClient((http.Request request) async {
        expect(request.headers['User-Agent'], kLiveDesktopUserAgent);
        throw http.ClientException('Connection reset by peer', request.url);
      });
      final _FakePageRenderer renderer = _FakePageRenderer(jytvListHtml);
      final GenericMatchScraper scraper = GenericMatchScraper(
        clientFactory: () => client,
        renderer: renderer,
      );
      final List<LiveMatch> matches = await scraper.fetchMatches(
        Uri.parse('https://jytv01.com/classify/live?type=-1'),
      );
      expect(matches, hasLength(1));
      expect(matches.single.title, 'NBA 鹈鹕-猛龙');
      expect(renderer.calls, hasLength(1));
      expect(renderer.calls.single.host, 'jytv01.com');
      expect(renderer.userAgents.single, kLiveDesktopUserAgent);
    });

    test('渲染兜底也失败时仍抛出原始请求错误', () async {
      final MockClient client = MockClient((http.Request request) async {
        return http.Response('not found', 404);
      });
      final GenericMatchScraper scraper = GenericMatchScraper(
        clientFactory: () => client,
        renderer: _FakePageRenderer(null),
      );
      await expectLater(
        scraper.fetchMatches(
          Uri.parse('https://jytv01.com/classify/live?type=-1'),
        ),
        throwsA(predicate((Object error) => error.toString().contains('404'))),
      );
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
