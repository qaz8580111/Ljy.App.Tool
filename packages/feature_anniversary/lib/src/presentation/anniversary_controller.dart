import 'dart:async';

import 'package:flutter/foundation.dart';

import '../domain/anniversary_countdown.dart';

/// 纪念日状态：秒级倒计时 + 跨天自动重算，切回前台主动纠偏。
///
/// 数据全部本地计算，没有网络请求，因此也没有加载态与错误态。
class AnniversaryController extends ChangeNotifier {
  AnniversaryController({DateTime Function()? clock})
    : _clock = clock ?? DateTime.now {
    _snapshot = anniversarySnapshotOf(now: _clock());
  }

  final DateTime Function() _clock;

  late AnniversarySnapshot _snapshot;
  Timer? _ticker;
  bool _disposed = false;

  AnniversarySnapshot get snapshot => _snapshot;

  /// 启动每秒刷新（幂等）。
  void start() {
    _ticker ??= Timer.periodic(const Duration(seconds: 1), (_) => refresh());
  }

  /// 立即重算一次；内容无变化时不触发重建。
  void refresh() {
    final AnniversarySnapshot next = anniversarySnapshotOf(now: _clock());
    if (next.sameAs(_snapshot)) return;
    _snapshot = next;
    if (_disposed) return;
    notifyListeners();
  }

  @override
  void dispose() {
    _disposed = true;
    _ticker?.cancel();
    _ticker = null;
    super.dispose();
  }
}
