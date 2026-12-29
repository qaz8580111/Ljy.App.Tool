import 'dart:typed_data';

/// FLV Tag 类型：只关心音频 / 视频，脚本（metadata）直接跳过。
enum FlvTagType { audio, video, script }

/// 一个完整的 FLV Tag。
class FlvTag {
  const FlvTag({
    required this.type,
    required this.timestampMs,
    required this.payload,
  });

  final FlvTagType type;
  final int timestampMs;
  final Uint8List payload;
}

/// 增量 FLV 解复用器：喂入 HTTP 分片字节，吐出已完整的音视频 Tag。
///
/// 只做容器层解析（不依赖任何原生插件），损坏数据按格式错误处理。
class FlvDemuxer {
  Uint8List _buffer = Uint8List(0);
  int _offset = 0;
  bool _headerDone = false;

  void addBytes(List<int> data) {
    if (data.isEmpty) return;
    final Uint8List chunk = data is Uint8List ? data : Uint8List.fromList(data);
    if (_offset == 0) {
      _buffer = _concat(_buffer, chunk);
    } else {
      _buffer = _concat(
        Uint8List.sublistView(_buffer, _offset),
        chunk,
      );
      _offset = 0;
    }
  }

  /// 解析当前缓冲区中所有完整 Tag；不足一个完整 Tag 的部分留在缓冲区等待下一片。
  List<FlvTag> parseTags() {
    final List<FlvTag> tags = <FlvTag>[];
    while (true) {
      if (!_headerDone) {
        if (_buffer.length - _offset < 9) break;
        if (_buffer[_offset] != 0x46 ||
            _buffer[_offset + 1] != 0x4C ||
            _buffer[_offset + 2] != 0x56) {
          throw const FormatException('数据不是有效的 FLV 流');
        }
        final int dataOffset = _readUint32(_buffer, _offset + 5);
        final int headerSize = dataOffset < 9 ? 9 : dataOffset;
        // 头部后紧跟 4 字节 PreviousTagSize0。
        if (_buffer.length - _offset < headerSize + 4) break;
        _offset += headerSize + 4;
        _headerDone = true;
        continue;
      }
      if (_buffer.length - _offset < 11) break;
      final int firstByte = _buffer[_offset];
      final int tagType = firstByte & 0x1F;
      final int dataSize =
          (_buffer[_offset + 1] << 16) |
          (_buffer[_offset + 2] << 8) |
          _buffer[_offset + 3];
      final int timestamp =
          (_buffer[_offset + 4] << 16) |
          (_buffer[_offset + 5] << 8) |
          _buffer[_offset + 6] |
          (_buffer[_offset + 7] << 24);
      final int tagTotal = 11 + dataSize + 4;
      if (_buffer.length - _offset < tagTotal) break;
      if (dataSize > 0) {
        final Uint8List payload = Uint8List.sublistView(
          _buffer,
          _offset + 11,
          _offset + 11 + dataSize,
        );
        if (tagType == 8) {
          tags.add(
            FlvTag(
              type: FlvTagType.audio,
              timestampMs: timestamp,
              payload: payload,
            ),
          );
        } else if (tagType == 9) {
          tags.add(
            FlvTag(
              type: FlvTagType.video,
              timestampMs: timestamp,
              payload: payload,
            ),
          );
        }
      }
      _offset += tagTotal;
    }
    if (_offset == _buffer.length) {
      _buffer = Uint8List(0);
      _offset = 0;
    } else if (_offset > 65536) {
      _buffer = Uint8List.fromList(Uint8List.sublistView(_buffer, _offset));
      _offset = 0;
    }
    return tags;
  }

  static Uint8List _concat(Uint8List a, Uint8List b) {
    if (a.isEmpty) return Uint8List.fromList(b);
    final Uint8List merged = Uint8List(a.length + b.length);
    merged.setRange(0, a.length, a);
    merged.setRange(a.length, merged.length, b);
    return merged;
  }

  static int _readUint32(Uint8List bytes, int offset) =>
      (bytes[offset] << 24) |
      (bytes[offset + 1] << 16) |
      (bytes[offset + 2] << 8) |
      bytes[offset + 3];
}
