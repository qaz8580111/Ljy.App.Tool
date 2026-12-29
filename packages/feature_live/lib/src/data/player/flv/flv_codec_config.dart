import 'dart:typed_data';

/// H.264 解码配置（来自 FLV 的 AVCDecoderConfigurationRecord）。
class AvcConfig {
  const AvcConfig({
    required this.lengthSize,
    required this.sps,
    required this.pps,
  });

  final int lengthSize;
  final List<Uint8List> sps;
  final List<Uint8List> pps;

  /// 解析 AVCDecoderConfigurationRecord；非法或不支持时返回 null。
  static AvcConfig? parse(Uint8List data) {
    if (data.length < 7) return null;
    final int lengthSize = (data[4] & 0x03) + 1;
    if (lengthSize != 1 && lengthSize != 2 && lengthSize != 4) return null;
    int offset = 5;
    final int spsCount = data[offset] & 0x1F;
    offset++;
    final List<Uint8List> sps = <Uint8List>[];
    for (int i = 0; i < spsCount; i++) {
      if (offset + 2 > data.length) return null;
      final int length = (data[offset] << 8) | data[offset + 1];
      offset += 2;
      if (length <= 0 || offset + length > data.length) return null;
      sps.add(Uint8List.sublistView(data, offset, offset + length));
      offset += length;
    }
    if (offset >= data.length) {
      return AvcConfig(lengthSize: lengthSize, sps: sps, pps: const <Uint8List>[]);
    }
    final int ppsCount = data[offset];
    offset++;
    final List<Uint8List> pps = <Uint8List>[];
    for (int i = 0; i < ppsCount; i++) {
      if (offset + 2 > data.length) return null;
      final int length = (data[offset] << 8) | data[offset + 1];
      offset += 2;
      if (length <= 0 || offset + length > data.length) return null;
      pps.add(Uint8List.sublistView(data, offset, offset + length));
      offset += length;
    }
    if (sps.isEmpty || pps.isEmpty) return null;
    return AvcConfig(lengthSize: lengthSize, sps: sps, pps: pps);
  }

  /// 把 AVCC（长度前缀）格式的一个访问单元转成 Annex-B（起始码前缀）。
  ///
  /// [prependParameterSets] 为 true（关键帧）时在最前面补 SPS / PPS。
  Uint8List toAnnexB(Uint8List avccPayload, {required bool prependParameterSets}) {
    final BytesBuilder out = BytesBuilder(copy: false);
    void writeStartCode() => out.add(const <int>[0, 0, 0, 1]);
    if (prependParameterSets) {
      for (final Uint8List unit in sps) {
        writeStartCode();
        out.add(unit);
      }
      for (final Uint8List unit in pps) {
        writeStartCode();
        out.add(unit);
      }
    }
    int offset = 0;
    while (offset + lengthSize <= avccPayload.length) {
      int size = 0;
      for (int i = 0; i < lengthSize; i++) {
        size = (size << 8) | avccPayload[offset + i];
      }
      offset += lengthSize;
      if (size <= 0 || offset + size > avccPayload.length) break;
      writeStartCode();
      out.add(Uint8List.sublistView(avccPayload, offset, offset + size));
      offset += size;
    }
    return out.takeBytes();
  }
}

/// AAC 解码配置（来自 FLV 的 AudioSpecificConfig）。
class AacConfig {
  const AacConfig({
    required this.objectType,
    required this.samplingIndex,
    required this.channelConfig,
  });

  final int objectType;
  final int samplingIndex;
  final int channelConfig;

  /// 解析 2 字节 AudioSpecificConfig（仅支持常见的 AAC-LC / HE-AAC 单层配置）。
  static AacConfig? parse(Uint8List data) {
    if (data.length < 2) return null;
    final int bit16 = (data[0] << 8) | data[1];
    int objectType = (bit16 >> 11) & 0x1F;
    int samplingIndex = (bit16 >> 7) & 0x0F;
    int channelConfig = (bit16 >> 3) & 0x0F;
    // 显式 SBR（HE-AAC）：objectType=5 时扩展配置里再取一次采样率。
    if (objectType == 5 && data.length >= 3) {
      final int ext = (data[2] << 8) | (data.length > 3 ? data[3] : 0);
      final int extSampling = (ext >> 7) & 0x0F;
      if (extSampling != 0) samplingIndex = extSampling;
      objectType = 2;
    }
    if (samplingIndex > 12 || channelConfig == 0) return null;
    if (objectType < 1 || objectType > 4) return null;
    return AacConfig(
      objectType: objectType,
      samplingIndex: samplingIndex,
      channelConfig: channelConfig,
    );
  }

  /// 为裸 AAC 帧生成 7 字节 ADTS 头（无 CRC）。
  Uint8List adtsHeader(int rawLength) {
    final int frameLength = rawLength + 7;
    final int profile = objectType - 1;
    final int b0 = 0xFF;
    final int b1 = 0xF1; // MPEG-4, layer 0, protection_absent=1
    final int b2 =
        ((profile & 0x03) << 6) |
        ((samplingIndex & 0x0F) << 2) |
        ((channelConfig >> 2) & 0x01);
    final int b3 =
        ((channelConfig & 0x03) << 6) | ((frameLength >> 11) & 0x03);
    final int b4 = (frameLength >> 3) & 0xFF;
    final int b5 = ((frameLength & 0x07) << 5) | 0x1F;
    final int b6 = 0xFC;
    return Uint8List.fromList(<int>[b0, b1, b2, b3, b4, b5, b6]);
  }
}
