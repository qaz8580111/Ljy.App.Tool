import 'package:feature_live/src/domain/entities/live_stream.dart';
import 'package:feature_live/src/utils/stream_url_utils.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  group('parseSiteInput', () {
    test('缺少协议时自动补 https', () {
      expect(parseSiteInput('agg.example.com')?.toString(), 'https://agg.example.com');
      expect(parseSiteInput('  http://agg.example.com/live  ')?.toString(), 'http://agg.example.com/live');
    });

    test('非法输入返回 null', () {
      expect(parseSiteInput(''), isNull);
      expect(parseSiteInput('   '), isNull);
      expect(parseSiteInput('ftp://agg.example.com'), isNull);
    });
  });

  group('extractMediaUrls', () {
    test('提取并还原被转义的媒体地址', () {
      const String text = r'''
        <script>var player = {"url":"https:\/\/cdn.example.com\/live\/a.m3u8?token=1\u0026sign=2"};</script>
        <iframe src="/frame/1"></iframe>
      ''';
      final List<String> urls = extractMediaUrls(text, base: 'https://agg.example.com/match/1');
      expect(urls, <String>['https://cdn.example.com/live/a.m3u8?token=1&sign=2']);
    });

    test('同一地址只保留一次，忽略非媒体链接', () {
      const String text = '''
        https://cdn.example.com/a.m3u8 https://cdn.example.com/a.m3u8
        https://cdn.example.com/b.flv https://cdn.example.com/page.html
      ''';
      final List<String> urls = extractMediaUrls(text);
      expect(urls, <String>[
        'https://cdn.example.com/a.m3u8',
        'https://cdn.example.com/b.flv',
      ]);
    });
  });

  group('resolveStreamUrl / detectStreamKind', () {
    test('相对地址按页面地址补全', () {
      expect(
        resolveStreamUrl('/live/a.m3u8', base: 'https://agg.example.com/match/1'),
        'https://agg.example.com/live/a.m3u8',
      );
      expect(resolveStreamUrl('javascript:void(0)'), isNull);
    });

    test('按后缀识别类型', () {
      expect(detectStreamKind('https://a.com/x/index.m3u8?t=1'), LiveStreamKind.hls);
      expect(detectStreamKind('https://a.com/x/live.flv'), LiveStreamKind.flv);
      expect(detectStreamKind('https://a.com/x/replay.mp4'), LiveStreamKind.mp4);
      expect(detectStreamKind('https://a.com/x/page'), LiveStreamKind.unknown);
    });

    test('从内嵌播放器地址的 query 参数解码出直连媒体', () {
      expect(
        extractEmbeddedMediaUrl(
          'https://bf1pc.jinqbfq.com/index.php?url=https%3A%2F%2Fbf.example.cn%2Flive%2F5040780.m3u8%3FtxSecret%3Dabc%26txTime%3D123&cover=x',
        ),
        'https://bf.example.cn/live/5040780.m3u8?txSecret=abc&txTime=123',
      );
      expect(
        extractEmbeddedMediaUrl('https://player.example.com/index.php?id=1'),
        isNull,
      );
    });
  });

  group('其他工具', () {
    test('去重键归一化协议与域名并去掉 fragment', () {
      expect(
        dedupeKey('HTTPS://CDN.Example.com/a.m3u8?t=1#frag'),
        'https://cdn.example.com/a.m3u8?t=1',
      );
    });

    test('从地址推断清晰度', () {
      expect(detectQuality('https://a.com/1080/index.m3u8'), '1080P');
      expect(detectQuality('https://a.com/hd/index.m3u8', context: '高清线路'), '720P');
      expect(detectQuality('https://a.com/index.m3u8'), '');
    });

    test('从标题提取开赛时间', () {
      expect(extractTimeText('湖人 VS 勇士 12月28日 09:30'), '12月28日09:30');
      expect(extractTimeText('凯尔特人 vs 热火 10:00'), '10:00');
      expect(extractTimeText('湖人 VS 勇士'), '');
    });
  });
}
