import 'dart:async';

import 'package:flutter/foundation.dart';

import '../data/models/oil_models.dart';
import '../domain/oil_countdown.dart';
import '../domain/oil_repository.dart';
import '../utils/oil_error.dart';

/// 油价页面状态：加载 / 刷新 + 端侧本地倒计时。
///
/// 倒计时基于 `NextWindowDeadline` 每秒校准，仅在展示值（天 / 时 / 分）变化时通知，
/// 避免无意义的整页重建；接口数据只在进入、下拉刷新与重试时请求。
class OilController extends ChangeNotifier {
  OilController(this._repository, {DateTime Function()? clock})
    : _clock = clock ?? DateTime.now;

  final OilRepository _repository;
  final DateTime Function() _clock;

  bool _loading = true;
  bool _refreshing = false;
  OilOverview? _overview;
  String? _error;
  OilCountdown? _countdown;
  Timer? _ticker;
  bool _disposed = false;

  bool get loading => _loading;
  OilOverview? get overview => _overview;
  String? get error => _error;
  OilCountdown? get countdown => _countdown;

  /// 当前时间：页面用它判断数据日期是否为当天。
  DateTime get now => _clock();

  /// 首次加载 / 错误页重试。
  Future<void> load() async {
    if (_disposed) return;
    _loading = true;
    _error = null;
    _notify();
    try {
      final OilOverview overview = await _repository.getOverview();
      if (_disposed) return;
      _overview = overview;
      _restartCountdown();
    } on Object catch (error) {
      if (_disposed) return;
      _error = oilErrorText(error);
    } finally {
      _loading = false;
      _notify();
    }
  }

  /// 下拉刷新：返回错误文案供页面 Toast 提示；已有数据时保留旧数据。
  Future<String?> refresh() async {
    if (_refreshing || _disposed) return null;
    _refreshing = true;
    try {
      final OilOverview overview = await _repository.getOverview();
      if (_disposed) return null;
      _overview = overview;
      _error = null;
      _restartCountdown();
      return null;
    } on Object catch (error) {
      if (_disposed) return null;
      final String message = oilErrorText(error);
      if (_overview == null) _error = message;
      return message;
    } finally {
      _refreshing = false;
      _notify();
    }
  }

  /// 回到前台时立即纠偏倒计时（后台可能挂起计时器）。
  void resumeCountdown() {
    if (_overview != null) _restartCountdown();
  }

  void _restartCountdown() {
    _ticker?.cancel();
    _ticker = null;
    _syncCountdown();
    final DateTime? target = _overview?.countdownTarget;
    if (target == null || _countdown?.expired == true) return;
    _ticker = Timer.periodic(
      const Duration(seconds: 1),
      (_) => _syncCountdown(),
    );
  }

  void _syncCountdown() {
    final DateTime? target = _overview?.countdownTarget;
    if (target == null) {
      if (_countdown != null) {
        _countdown = null;
        _notify();
      }
      return;
    }
    final OilCountdown next = OilCountdown.fromTarget(target, _clock());
    if (next.sameAs(_countdown)) return;
    _countdown = next;
    _notify();
    if (next.expired) {
      _ticker?.cancel();
      _ticker = null;
    }
  }

  void _notify() {
    if (!_disposed) notifyListeners();
  }

  @override
  void dispose() {
    _disposed = true;
    _ticker?.cancel();
    _ticker = null;
    super.dispose();
  }
}
