import 'dart:convert';

import 'package:feature_mortgage/src/data/models/mortgage_models.dart';
import 'package:feature_mortgage/src/data/mortgage_api_client.dart';
import 'package:feature_mortgage/src/data/mortgage_api_impl.dart';
import 'package:feature_mortgage/src/data/mortgage_exceptions.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';

void main() {
  group('MortgageApiClient', () {
    test('自定义前缀保留基础路径，body 字段与接口一致', () async {
      late http.Request captured;
      final MortgageApiClient client = MortgageApiClient(
        baseUrl: 'https://example.test/base/',
        apiPrefix: ' //test//Mortgage/ ',
        client: MockClient((http.Request request) async {
          captured = request;
          return http.Response.bytes(
            utf8.encode('每月还[3674.66]元'),
            200,
            headers: <String, String>{
              'content-type': 'text/plain; charset=utf-8',
            },
          );
        }),
      );

      final MortgageResult result = await MortgageApiImpl(client: client)
          .calculate(const MortgageRequest(total: 713188.62, month: 289, yearPer: 3.55));

      expect(result.raw, '每月还[3674.66]元');
      expect(captured.method, 'POST');
      expect(
        captured.url.toString(),
        'https://example.test/base/test/Mortgage/calhousemortage',
      );
      // 该接口不需要登录态，不能带 UserToken。
      expect(captured.headers.containsKey('UserToken'), isFalse);
      expect(captured.body, '{"total":713188.62,"month":289,"yearPer":3.55}');
    });

    test('前缀为空时提示配置键，且不发出请求', () async {
      final MortgageApiClient client = MortgageApiClient(
        baseUrl: 'https://example.test/',
        apiPrefix: ' /// ',
        client: MockClient((_) async => fail('不应发出 HTTP 请求')),
      );
      await expectLater(
        MortgageApiImpl(client: client).calculate(
          const MortgageRequest(total: 100000, month: 120, yearPer: 3),
        ),
        throwsA(
          isA<MortgageNetworkException>().having(
            (error) => error.message,
            'message',
            contains('MORTGAGE_API_PREFIX'),
          ),
        ),
      );
    });

    test('404 给出接口不存在提示', () async {
      final MortgageApiClient client = MortgageApiClient(
        baseUrl: 'https://example.test/',
        apiPrefix: 'test/Mortgage',
        client: MockClient((http.Request request) async {
          return http.Response('not found', 404);
        }),
      );

      expect(
        () => client.postPlain(client.calculatePath),
        throwsA(isA<MortgageNotFoundException>()),
      );
    });

    test('400 给出参数提示', () async {
      final MortgageApiClient client = MortgageApiClient(
        baseUrl: 'https://example.test/',
        apiPrefix: 'test/Mortgage',
        client: MockClient((http.Request request) async {
          return http.Response('bad request', 400);
        }),
      );

      expect(
        () => client.postPlain(client.calculatePath),
        throwsA(
          isA<MortgageApiException>().having(
            (MortgageApiException e) => e.message,
            'message',
            contains('参数不正确'),
          ),
        ),
      );
    });

    test('服务端返回 NaN 时按解析失败处理', () async {
      final MortgageApiClient client = MortgageApiClient(
        baseUrl: 'https://example.test/',
        apiPrefix: 'test/Mortgage',
        client: MockClient((http.Request request) async {
          return http.Response.bytes(
            utf8.encode('每月还[NaN]元'),
            200,
            headers: <String, String>{
              'content-type': 'text/plain; charset=utf-8',
            },
          );
        }),
      );

      expect(
        () => client.postPlain(client.calculatePath),
        throwsA(isA<MortgageParseException>()),
      );
    });

    test('空响应按解析失败处理', () async {
      final MortgageApiClient client = MortgageApiClient(
        baseUrl: 'https://example.test/',
        apiPrefix: 'test/Mortgage',
        client: MockClient((http.Request request) async {
          return http.Response('   ', 200);
        }),
      );

      expect(
        () => client.postPlain(client.calculatePath),
        throwsA(isA<MortgageParseException>()),
      );
    });
  });
}
