import 'dart:async';

import 'package:feature_live/src/data/scraper/stream_prober.dart';
import 'package:feature_live/src/domain/entities/live_stream.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;

/// 模拟 FLV 直播流：响应头立即返回 200，但响应体永不结束。
class _HangingBodyClient extends http.BaseClient {
  @override
  Future<http.StreamedResponse> send(http.BaseRequest request) async {
    return http.StreamedResponse(
      StreamController<List<int>>().stream,
      200,
      headers: const <String, String>{'content-type': 'video/x-flv'},
    );
  }
}

void main() {
  test('FLV 直播流拿到响应头即判定可用，不等待完整响应体', () async {
    final StreamProber prober = StreamProber(
      clientFactory: _HangingBodyClient.new,
      timeout: const Duration(milliseconds: 300),
    );
    final LiveStream stream = const LiveStream(
      url: 'https://cdn.example.com/live/stream.flv',
      kind: LiveStreamKind.flv,
    );

    final bool alive = await prober
        .probe(stream)
        .timeout(const Duration(seconds: 2));
    expect(alive, isTrue);
  });
}
