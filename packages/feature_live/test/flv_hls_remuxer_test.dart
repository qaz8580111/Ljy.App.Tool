import 'dart:typed_data';

import 'package:feature_live/src/data/player/flv/flv_codec_config.dart';
import 'package:feature_live/src/data/player/flv/flv_demuxer.dart';
import 'package:feature_live/src/data/player/flv/flv_hls_remuxer.dart';
import 'package:flutter_test/flutter_test.dart';

List<int> _be32(int value) => <int>[
  (value >> 24) & 0xFF,
  (value >> 16) & 0xFF,
  (value >> 8) & 0xFF,
  value & 0xFF,
];

List<int> _flvTag(int type, int timestampMs, List<int> payload) {
  final int size = payload.length;
  return <int>[
    type,
    (size >> 16) & 0xFF,
    (size >> 8) & 0xFF,
    size & 0xFF,
    (timestampMs >> 16) & 0xFF,
    (timestampMs >> 8) & 0xFF,
    timestampMs & 0xFF,
    (timestampMs >> 24) & 0xFF,
    0,
    0,
    0,
    ...payload,
    ..._be32(11 + size),
  ];
}

List<int> _flvHeader() => <int>[0x46, 0x4C, 0x56, 0x01, 0x05, 0, 0, 0, 9, 0, 0, 0, 0];

/// 构造最小可用的 AVCDecoderConfigurationRecord。
List<int> _avcConfigRecord() => <int>[
  1,
  66,
  0,
  30,
  0xFF, // lengthSizeMinusOne = 3（4 字节长度前缀）
  0xE1, // 1 个 SPS
  0,
  4,
  0x67,
  0x42,
  0x00,
  0x1E,
  1, // 1 个 PPS
  0,
  2,
  0x68,
  0xCE,
];

List<int> _videoTag(int timestampMs, {required bool keyframe, int cts = 0}) {
  final int naluLength = 4;
  return _flvTag(9, timestampMs, <int>[
    keyframe ? 0x17 : 0x27,
    1, // AVC NALU
    (cts >> 16) & 0xFF,
    (cts >> 8) & 0xFF,
    cts & 0xFF,
    ..._be32(naluLength),
    0x65,
    keyframe ? 0x88 : 0x9A,
    0x01,
    0x02,
  ]);
}

List<int> _audioRawTag(int timestampMs) => _flvTag(8, timestampMs, <int>[
  0xAF,
  1,
  0x21,
  0x10,
  0x05,
]);

List<int> _buildFlv({int durationMs = 4200}) {
  final List<int> bytes = <int>[..._flvHeader()];
  // 脚本 Tag（onMetaData）应被安全跳过。
  bytes.addAll(
    _flvTag(18, 0, <int>[2, 0, 0, 0, 0, 0, 0, 0, 0, 0]),
  );
  bytes.addAll(
    _flvTag(9, 0, <int>[0x17, 0, 0, 0, 0, ..._avcConfigRecord()]),
  );
  bytes.addAll(
    _flvTag(8, 0, <int>[0xAF, 0, 0x12, 0x10]),
  );
  for (int ts = 0; ts <= durationMs; ts += 40) {
    bytes.addAll(_videoTag(ts, keyframe: ts == 0 || ts % 2000 == 0));
    bytes.addAll(_audioRawTag(ts));
  }
  return bytes;
}

void main() {
  test('FlvDemuxer 增量解析并处理跨分片 Tag', () {
    final List<int> stream = <int>[
      ..._flvHeader(),
      ..._flvTag(9, 123, <int>[1, 2, 3]),
      ..._flvTag(8, 456, <int>[4, 5]),
    ];
    final FlvDemuxer demuxer = FlvDemuxer();
    final List<FlvTag> tags = <FlvTag>[];
    // 每次喂 3 字节，强制 Tag 被切碎。
    for (int i = 0; i < stream.length; i += 3) {
      final int end = i + 3 > stream.length ? stream.length : i + 3;
      demuxer.addBytes(stream.sublist(i, end));
      tags.addAll(demuxer.parseTags());
    }
    expect(tags, hasLength(2));
    expect(tags[0].type, FlvTagType.video);
    expect(tags[0].timestampMs, 123);
    expect(tags[0].payload, <int>[1, 2, 3]);
    expect(tags[1].type, FlvTagType.audio);
    expect(tags[1].timestampMs, 456);
    expect(tags[1].payload, <int>[4, 5]);
  });

  test('非 FLV 数据抛出格式错误', () {
    final FlvDemuxer demuxer = FlvDemuxer()..addBytes(<int>[1, 2, 3, 4, 5, 6, 7, 8, 9]);
    expect(demuxer.parseTags, throwsFormatException);
  });

  test('AvcConfig 转为 Annex-B 并在关键帧前补 SPS/PPS', () {
    final AvcConfig? config = AvcConfig.parse(
      Uint8List.fromList(_avcConfigRecord()),
    );
    expect(config, isNotNull);
    expect(config!.lengthSize, 4);
    expect(config.sps, hasLength(1));
    expect(config.pps, hasLength(1));

    final Uint8List nalu = Uint8List.fromList(<int>[
      ..._be32(4),
      0x65,
      0x88,
      0x01,
      0x02,
    ]);
    final Uint8List key = config.toAnnexB(nalu, prependParameterSets: true);
    expect(
      key.sublist(0, 4),
      <int>[0, 0, 0, 1],
    );
    expect(key.contains(0x67), isTrue);
    expect(key.contains(0x68), isTrue);
    final Uint8List inter = config.toAnnexB(nalu, prependParameterSets: false);
    expect(inter.length, 8);
    expect(inter.sublist(0, 4), <int>[0, 0, 0, 1]);
  });

  test('AacConfig 生成正确的 ADTS 头', () {
    final AacConfig? config = AacConfig.parse(
      Uint8List.fromList(<int>[0x12, 0x10]),
    );
    expect(config, isNotNull);
    expect(config!.objectType, 2);
    expect(config.samplingIndex, 4);
    expect(config.channelConfig, 2);
    final Uint8List header = config.adtsHeader(100);
    expect(header, hasLength(7));
    // frame_length = 107 = 0x06B：b3 低 2 位 + b4 + b5 高 3 位
    expect(((header[3] & 0x03) << 11) | (header[4] << 3) | (header[5] >> 5), 107);
    expect(header[0], 0xFF);
    expect(header[1] & 0xF0, 0xF0);
  });

  test('FlvHlsRemuxer 把 FLV 转成 HLS 播放列表与 TS 分片', () {
    final FlvHlsRemuxer remuxer = FlvHlsRemuxer();
    final List<int> flv = _buildFlv();
    // 模拟网络分片：每 500 字节喂一次。
    for (int i = 0; i < flv.length; i += 500) {
      final int end = i + 500 > flv.length ? flv.length : i + 500;
      remuxer.addBytes(flv.sublist(i, end));
    }
    expect(remuxer.error, isNull);
    expect(remuxer.hasMedia, isTrue);
    expect(remuxer.segments.length, greaterThanOrEqualTo(2));

    final HlsSegment first = remuxer.segments.first;
    expect(first.bytes.length % 188, 0);
    expect(first.bytes[0], 0x47);
    expect(first.bytes[188], 0x47);
    expect(first.durationSeconds, closeTo(2.0, 0.2));

    final String playlist = remuxer.playlist();
    expect(playlist, contains('#EXTM3U'));
    expect(playlist, contains('#EXT-X-TARGETDURATION:2'));
    expect(playlist, contains('#EXT-X-MEDIA-SEQUENCE:0'));
    expect(playlist, contains('seg0.ts'));
    expect(playlist, contains('seg1.ts'));
    expect(playlist, contains('#EXT-X-INDEPENDENT-SEGMENTS'));
    expect(remuxer.segmentBySequence(0), isNotNull);
    expect(remuxer.segmentBySequence(999), isNull);
  });

  test('非 H.264 视频返回明确错误', () {
    final FlvHlsRemuxer remuxer = FlvHlsRemuxer();
    remuxer.addBytes(<int>[
      ..._flvHeader(),
      ..._flvTag(9, 0, <int>[0x1C, 0, 0, 0, 0, 1, 2, 3]),
    ]);
    expect(remuxer.error, contains('H.264'));
    expect(remuxer.hasMedia, isFalse);
  });

  test('滑动窗口最多保留 maxSegments 个分片', () {
    final FlvHlsRemuxer remuxer = FlvHlsRemuxer(maxSegments: 2);
    remuxer.addBytes(_buildFlv(durationMs: 7000));
    expect(remuxer.segments.length, lessThanOrEqualTo(2));
    final String playlist = remuxer.playlist();
    expect(playlist, isNot(contains('#EXT-X-MEDIA-SEQUENCE:0')));
  });
}
