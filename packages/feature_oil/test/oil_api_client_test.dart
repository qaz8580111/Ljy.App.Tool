import 'dart:convert';

import 'package:feature_oil/src/data/models/oil_models.dart';
import 'package:feature_oil/src/data/oil_api_client.dart';
import 'package:feature_oil/src/data/oil_api_impl.dart';
import 'package:feature_oil/src/data/oil_exceptions.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';

http.Response _jsonResponse(Map<String, dynamic> body, {int status = 200}) {
  return http.Response.bytes(
    utf8.encode(jsonEncode(body)),
    status,
    headers: <String, String>{'content-type': 'application/json; charset=utf-8'},
  );
}

void main() {
  group('OilApiClient', () {
    test('GET 概览接口拼接前缀并按 PascalCase 解析', () async {
      late http.Request captured;
      final OilApiClient client = OilApiClient(
        baseUrl: 'https://example.test/base/',
        apiPrefix: ' api/AppOil ',
        client: MockClient((http.Request request) async {
          captured = request;
          return _jsonResponse(<String, dynamic>{
            'Code': 200,
            'Message': '获取成功',
            'Data': <String, dynamic>{
              'Region': '浙江杭州',
              'PriceDate': '2026-12-24 00:00:00',
              'UpdateTimeText': '11:44',
              'Price92': 7.99,
              'Price95': 8.49,
              'Unit': '元/升',
              'NextWindowDate': '2027-01-08 00:00:00',
              'NextWindowDateText': '2027年1月8日',
              'NextWindowDeadline': '2027-01-09 00:00:00',
              'Direction': '下调',
              'Change92': -0.19,
              'Change95': -0.19,
              'Trend': <Map<String, dynamic>>[
                <String, dynamic>{
                  'CycleDay': 1,
                  'PublishDate': '2026-12-24 00:00:00',
                  'Direction': '下调',
                  'Price92': 7.80,
                  'Price95': 8.30,
                },
              ],
            },
          });
        }),
      );

      final OilOverview overview = await OilApiImpl(
        client: client,
      ).getOverview();

      expect(captured.method, 'GET');
      expect(
        captured.url.toString(),
        'https://example.test/base/api/AppOil/GetOverview',
      );
      // 匿名接口，不能带登录态请求头。
      expect(captured.headers.containsKey('UserToken'), isFalse);
      expect(captured.headers['Accept'], 'application/json');
      expect(overview.region, '浙江杭州');
      expect(overview.price92, 7.99);
      expect(overview.price95, 8.49);
      expect(overview.change92, -0.19);
      expect(overview.trend.single.price92, 7.80);
      expect(overview.trend.single.price95, 8.30);
    });

    test('前缀为空时提示配置键，且不发出请求', () async {
      final OilApiClient client = OilApiClient(
        baseUrl: 'https://example.test/',
        apiPrefix: ' /// ',
        client: MockClient((_) async => fail('不应发出 HTTP 请求')),
      );

      await expectLater(
        OilApiImpl(client: client).getOverview(),
        throwsA(
          isA<OilNetworkException>().having(
            (OilNetworkException error) => error.message,
            'message',
            contains('OIL_API_PREFIX'),
          ),
        ),
      );
    });

    test('业务码非 200 时抛出服务端 Message', () async {
      final OilApiClient client = OilApiClient(
        baseUrl: 'https://example.test/',
        apiPrefix: 'test/AppOil',
        client: MockClient(
          (http.Request request) async => _jsonResponse(<String, dynamic>{
            'Code': 500,
            'Message': '数据库异常',
            'Data': null,
          }),
        ),
      );

      await expectLater(
        OilApiImpl(client: client).getOverview(),
        throwsA(
          isA<OilApiException>()
              .having((OilApiException error) => error.code, 'code', 500)
              .having((OilApiException error) => error.message, 'message', '数据库异常'),
        ),
      );
    });

    test('Data 缺失时按解析失败处理', () async {
      final OilApiClient client = OilApiClient(
        baseUrl: 'https://example.test/',
        apiPrefix: 'test/AppOil',
        client: MockClient(
          (http.Request request) async => _jsonResponse(<String, dynamic>{
            'Code': 200,
            'Message': '获取成功',
            'Data': null,
          }),
        ),
      );

      await expectLater(
        OilApiImpl(client: client).getOverview(),
        throwsA(isA<OilParseException>()),
      );
    });

    test('HTTP 200 的 HTML 响应按解析失败处理', () async {
      final OilApiClient client = OilApiClient(
        baseUrl: 'https://example.test/',
        apiPrefix: 'test/AppOil',
        client: MockClient(
          (http.Request request) async => http.Response(
            '<html>server error</html>',
            200,
            headers: <String, String>{'content-type': 'text/html; charset=utf-8'},
          ),
        ),
      );

      await expectLater(
        OilApiImpl(client: client).getOverview(),
        throwsA(isA<OilParseException>()),
      );
    });

    test('404 给出接口不存在提示', () async {
      final OilApiClient client = OilApiClient(
        baseUrl: 'https://example.test/',
        apiPrefix: 'test/AppOil',
        client: MockClient(
          (http.Request request) async => http.Response('not found', 404),
        ),
      );

      await expectLater(
        OilApiImpl(client: client).getOverview(),
        throwsA(isA<OilNotFoundException>()),
      );
    });

    test('基础地址无效时提示 OIL_BASE_URL', () async {
      final OilApiClient client = OilApiClient(
        baseUrl: 'not-a-url',
        apiPrefix: 'test/AppOil',
        client: MockClient((_) async => fail('不应发出 HTTP 请求')),
      );

      await expectLater(
        OilApiImpl(client: client).getOverview(),
        throwsA(
          isA<OilNetworkException>().having(
            (OilNetworkException error) => error.message,
            'message',
            contains('OIL_BASE_URL'),
          ),
        ),
      );
    });
  });
}
