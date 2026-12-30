import 'dart:typed_data';

/// 极简 MPEG-TS 复用器：把 H.264 / AAC 访问单元封装成 TS 包，供 AVPlayer 经 HLS 播放。
///
/// 固定 PID：PAT=0x0000、PMT=0x1000、视频=0x0100、音频=0x0101；
/// 每个访问单元一个 PES，PCR 打在视频首包的适配字段里。
class MpegTsMuxer {
  MpegTsMuxer() {
    _writePat();
    _writePmt();
  }

  static const int _pidPat = 0x0000;
  static const int _pidPmt = 0x1000;
  static const int _pidVideo = 0x0100;
  static const int _pidAudio = 0x0101;
  static const int _streamTypeH264 = 0x1B;
  static const int _streamTypeAacAdts = 0x0F;

  final Map<int, int> _continuity = <int, int>{};
  final BytesBuilder _output = BytesBuilder(copy: false);
  bool _hasAudio = true;

  /// 当前是否输出音频流（PMT 需要在知道是否存在音频后重建）。
  void setHasAudio(bool value) {
    if (_hasAudio == value) return;
    _hasAudio = value;
    _continuity.clear();
    _writePat();
    _writePmt();
  }

  /// 重新输出 PAT / PMT 表（每个 HLS 分片开头都需要，供播放器随时解析节目信息）。
  void writeTables() {
    _writePat();
    _writePmt();
  }

  /// 写入一个 H.264 访问单元（Annex-B 格式）。
  ///
  /// [dtsMs] / [ptsMs] 为毫秒时间戳（PTS = DTS + CTS），内部换算 90kHz。
  void writeVideo(Uint8List annexB, {required int dtsMs, required int ptsMs}) {
    if (annexB.isEmpty) return;
    final int dts = dtsMs * 90;
    final int pts = ptsMs * 90;
    final Uint8List pes = _buildPes(
      streamId: 0xE0,
      pts: pts < 0 ? 0 : pts,
      dts: dts < 0 ? 0 : dts,
      hasDts: pts != dts,
      payload: annexB,
    );
    _writePesPackets(_pidVideo, pes, pcr: dts < 0 ? 0 : dts);
  }

  /// 写入一个已带 ADTS 头的 AAC 帧。
  void writeAudio(Uint8List adtsFrame, {required int dtsMs}) {
    if (adtsFrame.isEmpty) return;
    final int pts = dtsMs < 0 ? 0 : dtsMs * 90;
    final Uint8List pes = _buildPes(
      streamId: 0xC0,
      pts: pts,
      dts: pts,
      hasDts: false,
      payload: adtsFrame,
    );
    _writePesPackets(_pidAudio, pes);
  }

  /// 取出已写入的全部 TS 字节（用于切分 HLS 分片）。
  Uint8List takeBytes() => _output.takeBytes();

  Uint8List _buildPes({
    required int streamId,
    required int pts,
    required int dts,
    required bool hasDts,
    required Uint8List payload,
  }) {
    final int headerDataLength = hasDts ? 10 : 5;
    int pesPacketLength = 3 + headerDataLength + payload.length;
    if (pesPacketLength > 0xFFFF) pesPacketLength = 0; // 视频大帧用无界长度
    final BytesBuilder pes = BytesBuilder(copy: false);
    pes.add(<int>[
      0x00,
      0x00,
      0x01,
      streamId,
      (pesPacketLength >> 8) & 0xFF,
      pesPacketLength & 0xFF,
      0x80,
      hasDts ? 0xC0 : 0x80,
      headerDataLength,
    ]);
    _writeTimestamp(pes, pts, marker: hasDts ? 0x30 : 0x20);
    if (hasDts) _writeTimestamp(pes, dts, marker: 0x10);
    pes.add(payload);
    return pes.takeBytes();
  }

  static void _writeTimestamp(
    BytesBuilder out,
    int value, {
    required int marker,
  }) {
    final int v = value & 0x1FFFFFFFF;
    out.add(<int>[
      marker | (((v >> 30) & 0x07) << 1) | 0x01,
      (v >> 22) & 0xFF,
      (((v >> 15) & 0x7F) << 1) | 0x01,
      (v >> 7) & 0xFF,
      ((v & 0x7F) << 1) | 0x01,
    ]);
  }

  void _writePesPackets(int pid, Uint8List pes, {int? pcr}) {
    int offset = 0;
    bool first = true;
    while (offset < pes.length) {
      final int remaining = pes.length - offset;
      final bool attachPcr = first && pcr != null;
      first = false;
      final int maxPayload = attachPcr ? 176 : 184;
      final int payloadLen = remaining < maxPayload ? remaining : maxPayload;
      final int adaptLen = 183 - payloadLen;

      final Uint8List packet = Uint8List(188);
      packet[0] = 0x47;
      final int pusi = offset == 0 ? 0x40 : 0;
      packet[1] = pusi | ((pid >> 8) & 0x1F);
      packet[2] = pid & 0xFF;
      // adaptLen < 0 表示 payload 刚好占满 184 字节，无需适配字段；
      // adaptLen == 0 时仍需 1 字节的适配字段长度（值为 0），否则会多拷 1 字节。
      final bool hasAdapt = adaptLen >= 0;
      packet[3] = (hasAdapt ? 0x30 : 0x10) | (_nextContinuity(pid) & 0x0F);

      int payloadStart = 4;
      if (hasAdapt) {
        packet[4] = adaptLen;
        int pos = 5;
        if (adaptLen > 0) {
          if (attachPcr) {
            packet[pos++] = 0x10; // PCR_flag
            _writePcr(packet, pos, pcr);
            pos += 6;
          } else {
            packet[pos++] = 0x00; // 仅填充
          }
          while (pos < 5 + adaptLen) {
            packet[pos++] = 0xFF;
          }
        }
        payloadStart = 5 + adaptLen;
      }
      final int copyLen = 188 - payloadStart;
      packet.setRange(payloadStart, payloadStart + copyLen, pes, offset);
      offset += copyLen;
      _output.add(packet);
    }
  }

  static void _writePcr(Uint8List packet, int offset, int pcrBase) {
    final int base = pcrBase & 0x1FFFFFFFF;
    packet[offset] = (base >> 25) & 0xFF;
    packet[offset + 1] = (base >> 17) & 0xFF;
    packet[offset + 2] = (base >> 9) & 0xFF;
    packet[offset + 3] = (base >> 1) & 0xFF;
    packet[offset + 4] = ((base & 0x01) << 7) | 0x7E;
    packet[offset + 5] = 0x00;
  }

  int _nextContinuity(int pid) {
    final int next = ((_continuity[pid] ?? 0) + 1) & 0x0F;
    _continuity[pid] = next;
    return next;
  }

  void _writePat() {
    final List<int> section = <int>[
      0x00,
      0xB0,
      0x0D,
      0x00,
      0x01,
      0xC1,
      0x00,
      0x00,
      0x00,
      0x01,
      0xE0 | ((_pidPmt >> 8) & 0x1F),
      _pidPmt & 0xFF,
    ];
    _writePsi(_pidPat, section);
  }

  void _writePmt() {
    final List<int> streams = <int>[
      _streamTypeH264,
      0xE0 | ((_pidVideo >> 8) & 0x1F),
      _pidVideo & 0xFF,
      0xF0,
      0x00,
      if (_hasAudio) ...<int>[
        _streamTypeAacAdts,
        0xE0 | ((_pidAudio >> 8) & 0x1F),
        _pidAudio & 0xFF,
        0xF0,
        0x00,
      ],
    ];
    final int sectionLength = 9 + streams.length + 4;
    final List<int> section = <int>[
      0x02,
      0xB0 | ((sectionLength >> 8) & 0x0F),
      sectionLength & 0xFF,
      0x00,
      0x01,
      0xC1,
      0x00,
      0x00,
      0xE0 | ((_pidVideo >> 8) & 0x1F),
      _pidVideo & 0xFF,
      0xF0,
      0x00,
      ...streams,
    ];
    _writePsi(_pidPmt, section);
  }

  void _writePsi(int pid, List<int> sectionWithoutCrc) {
    final List<int> full = <int>[
      ...sectionWithoutCrc,
      ..._crc32(sectionWithoutCrc),
    ];
    final Uint8List packet = Uint8List(188);
    packet[0] = 0x47;
    packet[1] = 0x40 | ((pid >> 8) & 0x1F);
    packet[2] = pid & 0xFF;
    packet[3] = 0x10 | (_nextContinuity(pid) & 0x0F);
    packet[4] = 0x00; // pointer_field
    for (int i = 0; i < full.length && 5 + i < 188; i++) {
      packet[5 + i] = full[i];
    }
    for (int i = 5 + full.length; i < 188; i++) {
      packet[i] = 0xFF;
    }
    _output.add(packet);
  }

  static List<int> _crc32(List<int> bytes) {
    int crc = 0xFFFFFFFF;
    for (final int byte in bytes) {
      crc ^= (byte & 0xFF) << 24;
      for (int i = 0; i < 8; i++) {
        crc = (crc & 0x80000000) != 0
            ? ((crc << 1) ^ 0x04C11DB7) & 0xFFFFFFFF
            : (crc << 1) & 0xFFFFFFFF;
      }
    }
    return <int>[
      (crc >> 24) & 0xFF,
      (crc >> 16) & 0xFF,
      (crc >> 8) & 0xFF,
      crc & 0xFF,
    ];
  }
}
