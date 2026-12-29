import 'dart:typed_data';

import 'flv_codec_config.dart';
import 'flv_demuxer.dart';
import 'mpegts_muxer.dart';

/// 一个 HLS 分片（TS 字节 + 时长）。
class HlsSegment {
  const HlsSegment({
    required this.sequence,
    required this.bytes,
    required this.durationSeconds,
  });

  final int sequence;
  final Uint8List bytes;
  final double durationSeconds;
}

/// 把 FLV 直播流实时重封装为 HLS（MPEG-TS 分片）：
/// FLV(H.264/AAC) → Annex-B / ADTS → MPEG-TS → 2 秒分片 + 滑动窗口播放列表。
///
/// 这样 iOS 系统 AVPlayer 就能直接播放原本只支持 FLV 的线路。
class FlvHlsRemuxer {
  FlvHlsRemuxer({this.segmentDurationMs = 2000, this.maxSegments = 6});

  final int segmentDurationMs;
  final int maxSegments;

  final FlvDemuxer _demuxer = FlvDemuxer();
  final MpegTsMuxer _muxer = MpegTsMuxer();
  final List<HlsSegment> _segments = <HlsSegment>[];

  AvcConfig? _avc;
  AacConfig? _aac;
  bool _started = false;
  bool _failed = false;
  String? error;
  int _baseDtsMs = 0;
  int _segmentStartMs = 0;
  int _nextSequence = 0;

  List<HlsSegment> get segments => List<HlsSegment>.unmodifiable(_segments);

  bool get hasMedia => _segments.isNotEmpty;

  /// 当前播放列表文本（供 AVPlayer 轮询）。
  String playlist() {
    final StringBuffer buffer = StringBuffer()
      ..writeln('#EXTM3U')
      ..writeln('#EXT-X-VERSION:3')
      ..writeln(
        '#EXT-X-TARGETDURATION:${(segmentDurationMs / 1000).ceil()}',
      )
      ..writeln('#EXT-X-MEDIA-SEQUENCE:${_segments.first.sequence}')
      ..writeln('#EXT-X-INDEPENDENT-SEGMENTS');
    for (final HlsSegment segment in _segments) {
      buffer
        ..writeln('#EXTINF:${segment.durationSeconds.toStringAsFixed(3)},')
        ..writeln('seg${segment.sequence}.ts');
    }
    return buffer.toString();
  }

  HlsSegment? segmentBySequence(int sequence) {
    for (final HlsSegment segment in _segments) {
      if (segment.sequence == sequence) return segment;
    }
    return null;
  }

  /// 喂入 FLV 字节分片；解析失败或编码不支持时置 [error]。
  void addBytes(List<int> data) {
    if (_failed || data.isEmpty) return;
    try {
      _demuxer.addBytes(data);
      for (final FlvTag tag in _demuxer.parseTags()) {
        if (tag.type == FlvTagType.video) {
          _onVideoTag(tag);
        } else {
          _onAudioTag(tag);
        }
        if (_failed) break;
      }
    } on FormatException catch (failure) {
      _fail(failure.message);
    } on Object {
      _fail('直播流解析失败');
    }
  }

  void _onVideoTag(FlvTag tag) {
    final Uint8List payload = tag.payload;
    if (payload.length < 5) return;
    final int frameType = (payload[0] >> 4) & 0x0F;
    final int codecId = payload[0] & 0x0F;
    if (codecId != 7) {
      // 仅 H.264；H.265 等编码 iOS AVPlayer 的 HLS 通道不支持。
      _fail('该 FLV 流使用非 H.264 编码，暂不支持在当前设备播放');
      return;
    }
    final int packetType = payload[1];
    if (packetType == 0) {
      _avc = AvcConfig.parse(Uint8List.sublistView(payload, 5));
      return;
    }
    if (packetType != 1) return;
    final AvcConfig? config = _avc;
    if (config == null) return;
    final bool keyframe = frameType == 1;
    if (!_started && !keyframe) return; // 从首个关键帧开始解码
    final int cts =
        ((payload[2] << 16) | (payload[3] << 8) | payload[4]);
    final int signedCts = cts >= 0x800000 ? cts - 0x1000000 : cts;
    final Uint8List annexB = config.toAnnexB(
      Uint8List.sublistView(payload, 5),
      prependParameterSets: keyframe,
    );
    if (annexB.isEmpty) return;
    if (!_started) {
      _started = true;
      _baseDtsMs = tag.timestampMs;
      _segmentStartMs = tag.timestampMs;
    }
    _cutSegmentIfNeeded(tag.timestampMs);
    final int dts = tag.timestampMs - _baseDtsMs;
    _muxer.writeVideo(annexB, dtsMs: dts, ptsMs: dts + signedCts);
  }

  void _onAudioTag(FlvTag tag) {
    if (!_started) return;
    final Uint8List payload = tag.payload;
    if (payload.length < 2) return;
    final int soundFormat = (payload[0] >> 4) & 0x0F;
    if (soundFormat != 10) return; // 仅 AAC，其他音频格式直接忽略（静音视频）
    final int packetType = payload[1];
    if (packetType == 0) {
      final AacConfig? parsed = AacConfig.parse(
        Uint8List.sublistView(payload, 2),
      );
      if (parsed != null) {
        _aac = parsed;
        _muxer.setHasAudio(true);
      }
      return;
    }
    if (packetType != 1) return;
    final AacConfig? config = _aac;
    if (config == null) return;
    final Uint8List raw = Uint8List.sublistView(payload, 2);
    if (raw.isEmpty) return;
    final BytesBuilder frameBuilder = BytesBuilder(copy: false)
      ..add(config.adtsHeader(raw.length))
      ..add(raw);
    final Uint8List frame = frameBuilder.takeBytes();
    _cutSegmentIfNeeded(tag.timestampMs);
    _muxer.writeAudio(frame, dtsMs: tag.timestampMs - _baseDtsMs);
  }

  void _cutSegmentIfNeeded(int timestampMs) {
    final int elapsed = timestampMs - _segmentStartMs;
    if (elapsed < segmentDurationMs) return;
    _flushSegment(elapsed);
    _segmentStartMs = timestampMs;
  }

  void _flushSegment(int durationMs) {
    final Uint8List bytes = _muxer.takeBytes();
    if (bytes.isEmpty) return;
    final HlsSegment segment = HlsSegment(
      sequence: _nextSequence++,
      bytes: bytes,
      durationSeconds: durationMs / 1000,
    );
    _segments.add(segment);
    while (_segments.length > maxSegments) {
      _segments.removeAt(0);
    }
  }

  /// 结束推送：把最后一个未满 2 秒的分片也发布出去。
  void flush() {
    if (_failed || !_started) return;
    _flushSegment(segmentDurationMs);
  }

  /// 外部拉流失败（如网络断开）时由中继层标记。
  void markFailed(String message) => _fail(message);

  void _fail(String message) {
    if (_failed) return;
    _failed = true;
    error = message;
  }
}
