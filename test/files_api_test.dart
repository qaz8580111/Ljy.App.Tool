import 'dart:convert';
import 'dart:typed_data';

import 'package:cross_file/cross_file.dart';

import 'package:feature_files/src/data/files_api.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';

void main() {
  test('文件分页拼接部署目录和配置前缀，并保留中文文件名', () async {
    final api = FilesApi(
      baseUrl: 'https://example.test/deployment',
      apiPrefix: 'api/SysFile',
      client: MockClient((request) async {
        expect(request.url.path, '/deployment/api/SysFile/List');
        expect(request.url.queryParameters, {
          'pageIndex': '1',
          'pageSize': '20',
        });
        return http.Response.bytes(
          utf8.encode(
            jsonEncode({
              'Code': 200,
              'Message': '获取成功',
              'Data': {
                'PageIndex': 1,
                'PageSize': 20,
                'Total': 21,
                'Rows': [
                  {
                    'Id': 123,
                    'FileName': '示例.pdf',
                    'FileSize': 2048,
                    'CreateTime': '2026-12-15 10:30:00',
                  },
                ],
              },
            }),
          ),
          200,
          headers: {'content-type': 'application/json'},
        );
      }),
    );
    final page = await api.list(pageIndex: 1);
    expect(page.hasMore, isTrue);
    expect(page.rows.single.id, '123');
    expect(page.rows.single.fileName, '示例.pdf');
  });

  test('HTTP 200 的 HTML 不是成功的列表或下载响应', () async {
    final api = FilesApi(
      baseUrl: 'https://example.test',
      apiPrefix: 'api/SysFile',
      client: MockClient(
        (request) async => http.Response(
          '<html>server error</html>',
          200,
          headers: {'content-type': 'text/html; charset=utf-8'},
        ),
      ),
    );
    await expectLater(api.list(pageIndex: 1), throwsException);
    await expectLater(
      api.download(
        const SysFileItem(
          id: '1',
          fileName: 'test.pdf',
          fileSize: 123,
          createTime: '',
        ),
      ),
      throwsException,
    );
  });

  test('小文件使用 multipart 的 file 字段上传', () async {
    final api = FilesApi(
      baseUrl: 'https://example.test',
      apiPrefix: 'api/SysFile',
      client: MockClient((request) async {
        expect(request.method, 'POST');
        expect(request.url.path, '/api/SysFile/Upload');
        expect(
          request.headers['content-type'],
          startsWith('multipart/form-data;'),
        );
        expect(request.body, contains('name="file"; filename="tiny.txt"'));
        expect(request.body, contains('hello'));
        return http.Response(
          '{"Code":200,"Message":"OK","Data":{"Id":1,"FileName":"tiny.txt","FileSize":5,"CreateTime":"2026-12-16 10:00:00"}}',
          200,
          headers: {'content-type': 'application/json'},
        );
      }),
    );
    final item = await api.upload(
      XFile.fromData(
        Uint8List.fromList(utf8.encode('hello')),
        path: 'tiny.txt',
        name: 'tiny.txt',
      ),
    );
    expect(item.fileSize, 5);
  });

  test('删除不要求 Data，也不发送请求体', () async {
    final api = FilesApi(
      baseUrl: 'https://example.test',
      apiPrefix: 'api/SysFile',
      client: MockClient((request) async {
        expect(request.method, 'DELETE');
        expect(request.url.queryParameters, {'id': '1'});
        expect(request.bodyBytes, isEmpty);
        return http.Response(
          '{"Code":200,"Message":"OK"}',
          200,
          headers: {'content-type': 'application/json'},
        );
      }),
    );
    await api.delete('1');
  });
}
