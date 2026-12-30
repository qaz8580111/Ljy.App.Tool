import 'dart:convert';

import 'package:feature_live/src/data/scraper/anlan_match_scraper.dart';
import 'package:feature_live/src/domain/entities/live_match.dart';
import 'package:feature_live/src/domain/entities/live_stream.dart';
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

void main() {
  group('AnlanMatchScraper', () {
    test('只匹配 021anlan.com 域名', () {
      final AnlanMatchScraper scraper = AnlanMatchScraper();
      expect(
        scraper.supports(Uri.parse('https://jzbbsgmf.021anlan.com/')),
        isTrue,
      );
      expect(scraper.supports(Uri.parse('https://021anlan.com/')), isTrue);
      expect(scraper.supports(Uri.parse('https://jytv01.com/')), isFalse);
    });

    test('从 SPA 接口解析篮球场次（直播中/未开赛/完场去重合并）', () async {
      final MockClient client = MockClient((http.Request request) async {
        expect(request.url.host, 'jzbbsgmf.021anlan.com');
        expect(request.url.path, '/prod-api/match/list/new2');
        expect(request.url.queryParameters['type'], '2');
        return _jsonResponse(<String, Object>{
          'code': 200,
          'data': <String, Object>{
            'topList': <Object>[
              <String, Object>{
                'id': 3931910,
                'name': 'NBA',
                'hteam_name': '波特兰开拓者',
                'ateam_name': '布鲁克林篮网',
                'matchtime': '2026-12-30 11:00:00',
                'status_up': 2,
                'status_up_name': '2',
              },
              <String, Object>{
                'id': 3931907,
                'name': 'NBA',
                'hteam_name': '达拉斯独行侠',
                'ateam_name': '迈阿密热火',
                'matchtime': '2026-12-30 09:00:00',
                'status_up': 8,
                'status_up_name': '8',
              },
            ],
            'dataList': <Object>[
              <String, Object>{
                'id': 3931920,
                'name': 'NBA',
                'hteam_name': '洛杉矶湖人',
                'ateam_name': '休斯顿火箭',
                'matchtime': '2026-12-30 11:30:00',
                'status_up': 1,
                'status_up_name': 1,
              },
            ],
            'overList': <Object>[
              <String, Object>{
                'id': 3931910,
                'name': 'NBA',
                'hteam_name': '波特兰开拓者',
                'ateam_name': '布鲁克林篮网',
                'matchtime': '2026-12-30 11:00:00',
                'status_up': 2,
                'status_up_name': '2',
              },
            ],
          },
        });
      });
      final AnlanMatchScraper scraper = AnlanMatchScraper(
        clientFactory: () => client,
      );
      final List<LiveMatch> matches = await scraper.fetchMatches(
        Uri.parse('https://jzbbsgmf.021anlan.com/'),
      );
      expect(matches, hasLength(3));
      expect(matches[0].title, '波特兰开拓者 VS 布鲁克林篮网');
      expect(matches[0].league, 'NBA');
      expect(matches[0].startTimeText, '11:00');
      expect(matches[0].statusText, '进行中');
      expect(
        matches[0].detailUrl,
        'https://jzbbsgmf.021anlan.com/prod-api/match/detail?mid=3931910&type=2',
      );
      expect(matches[1].statusText, '完场');
      expect(matches[2].statusText, '未开赛');
    });

    test('详情接口解析直连 flv 线路并跳过非媒体地址', () async {
      final MockClient client = MockClient((http.Request request) async {
        expect(request.url.path, '/prod-api/match/detail');
        expect(request.url.queryParameters['mid'], '3931910');
        expect(request.url.queryParameters['type'], '2');
        return _jsonResponse(<String, Object>{
          'code': 200,
          'data': <String, Object>{
            'matchinfo': <String, Object>{
              'live_urls': <Object>[
                <String, Object>{
                  'name': '动画',
                  'url': 'https://jzbbsgmf.021anlan.com/animation/3931910',
                },
                <String, Object>{
                  'name': '龙星',
                  'url':
                      'https://3cf60a13-zbpull3.sdhuahang.net/live/439204153394388845.flv',
                  'standardStream':
                      'https://3cf60a13-zbpull3.sdhuahang.net/live/439204153394388845_sd.flv',
                },
              ],
            },
          },
        });
      });
      final AnlanMatchScraper scraper = AnlanMatchScraper(
        clientFactory: () => client,
      );
      final List<LiveStream> streams = await scraper.fetchStreams(
        const LiveMatch(
          id: 'anlan:3931910',
          title: '波特兰开拓者 VS 布鲁克林篮网',
          detailUrl:
              'https://jzbbsgmf.021anlan.com/prod-api/match/detail?mid=3931910&type=2',
        ),
      );
      expect(streams, hasLength(3));
      expect(streams[0].kind, LiveStreamKind.flv);
      expect(streams[0].label, '龙星');
      expect(streams[0].referer, 'https://jzbbsgmf.021anlan.com/');
      expect(streams[1].kind, LiveStreamKind.flv);
      expect(streams[1].label, '龙星·标清');
      expect(streams.last.kind, LiveStreamKind.page);
      expect(streams.last.origin, 'page');
    });

    test('没有可用直连线路时返回站点首页作为网页兜底', () async {
      final MockClient client = MockClient((http.Request request) async {
        return _jsonResponse(<String, Object>{
          'code': 200,
          'data': <String, Object>{
            'matchinfo': <String, Object>{'live_urls': <Object>[]},
          },
        });
      });
      final AnlanMatchScraper scraper = AnlanMatchScraper(
        clientFactory: () => client,
      );
      final List<LiveStream> streams = await scraper.fetchStreams(
        const LiveMatch(
          id: 'anlan:1',
          title: 'A VS B',
          detailUrl:
              'https://jzbbsgmf.021anlan.com/prod-api/match/detail?mid=1&type=2',
        ),
      );
      expect(streams, hasLength(1));
      expect(streams.single.kind, LiveStreamKind.page);
      expect(streams.single.url, 'https://jzbbsgmf.021anlan.com/');
    });
  });
}
