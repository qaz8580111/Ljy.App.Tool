import 'dart:convert';

import 'package:feature_live/src/data/network/sys_dic_live_source_repository.dart';
import 'package:feature_live/src/domain/entities/live_source_option.dart';
import 'package:feature_live/src/utils/live_error.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';

http.Response _jsonResponse(
  Object body, {
  int statusCode = 200,
}) => http.Response.bytes(
  utf8.encode(jsonEncode(body)),
  statusCode,
  headers: const <String, String>{
    'content-type': 'application/json; charset=utf-8',
  },
);

void main() {
  test('请求 GetOptions 并解析直播源下拉选项', () async {
    Uri? captured;
    final SysDicLiveSourceRepository repository = SysDicLiveSourceRepository(
      baseUrl: 'https://bk.example.com/',
      client: MockClient((http.Request request) async {
        captured = request.url;
        return _jsonResponse(<String, Object?>{
          'Code': 200,
          'Message': '获取成功',
          'Data': <Object?>[
            <String, Object?>{
              'Label': '鲸鱼',
              'Value': 'https://jytv01.com/classify/live?type=-1',
            },
            <String, Object?>{
              'Label': '咪咕',
              'Value': 'https://wulou-live-migu.com/Live-video/NBA/',
            },
          ],
        });
      }),
    );

    final List<LiveSourceOption> options = await repository.loadOptions();

    expect(captured?.path, '/api/SysDic/GetOptions');
    expect(captured?.queryParameters, <String, String>{
      'category': 'LIVE',
      'key': 'SOURCE_URL',
    });
    expect(options, hasLength(2));
    expect(options[0].label, '鲸鱼');
    expect(options[0].url, 'https://jytv01.com/classify/live?type=-1');
    expect(options[1].label, '咪咕');
  });

  test('跳过非法地址并去重，缺失 Label 时用域名兜底', () async {
    final SysDicLiveSourceRepository repository = SysDicLiveSourceRepository(
      baseUrl: 'https://bk.example.com',
      client: MockClient((http.Request request) async {
        return _jsonResponse(<String, Object?>{
          'Code': 200,
          'Data': <Object?>[
            <String, Object?>{'Label': '', 'Value': 'https://agg.example.com/a'},
            <String, Object?>{'Label': '重复', 'Value': 'https://agg.example.com/a'},
            <String, Object?>{'Label': '非链接', 'Value': 'not-a-url'},
            <String, Object?>{'Label': '脚本', 'Value': 'javascript:alert(1)'},
          ],
        });
      }),
    );

    final List<LiveSourceOption> options = await repository.loadOptions();

    expect(options, hasLength(1));
    expect(options.single.label, 'agg.example.com');
    expect(options.single.url, 'https://agg.example.com/a');
  });

  test('业务码非 200 时抛出后台提示文案', () async {
    final SysDicLiveSourceRepository repository = SysDicLiveSourceRepository(
      baseUrl: 'https://bk.example.com',
      client: MockClient((http.Request request) async {
        return _jsonResponse(<String, Object?>{
          'Code': 500,
          'Message': '字典不存在',
        });
      }),
    );

    await expectLater(
      repository.loadOptions(),
      throwsA(
        isA<LiveException>().having(
          (LiveException e) => e.message,
          'message',
          contains('字典不存在'),
        ),
      ),
    );
  });

  test('HTTP 异常状态返回可读错误', () async {
    final SysDicLiveSourceRepository repository = SysDicLiveSourceRepository(
      baseUrl: 'https://bk.example.com',
      client: MockClient((http.Request request) async {
        return http.Response('<html>error</html>', 502);
      }),
    );

    await expectLater(
      repository.loadOptions(),
      throwsA(
        isA<LiveException>().having(
          (LiveException e) => e.message,
          'message',
          contains('502'),
        ),
      ),
    );
  });

  test('未配置 LIVE_BASE_URL 时提示配置方式', () async {
    final SysDicLiveSourceRepository repository = SysDicLiveSourceRepository(
      baseUrl: '',
      client: MockClient((http.Request request) async => _jsonResponse(<String, Object?>{})),
    );

    await expectLater(
      repository.loadOptions(),
      throwsA(
        isA<LiveException>().having(
          (LiveException e) => e.message,
          'message',
          contains('LIVE_BASE_URL'),
        ),
      ),
    );
  });
}
