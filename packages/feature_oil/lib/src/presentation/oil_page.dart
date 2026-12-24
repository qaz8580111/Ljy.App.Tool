import 'package:app_core/app_core.dart';
import 'package:app_ui/app_ui.dart';
import 'package:material_ui/material_ui.dart';

import '../data/models/oil_models.dart';
import '../domain/oil_repository.dart';
import '../utils/oil_theme.dart';
import '../utils/oil_toast.dart';
import 'oil_controller.dart';
import 'widgets/oil_predict_card.dart';
import 'widgets/oil_price_card.dart';
import 'widgets/oil_trend_card.dart';
import 'widgets/oil_window_card.dart';

/// 油价首页：今日油价 / 调价窗口倒计时 / 本轮预测 / 本周期趋势。
///
/// 进入时请求一次，下拉刷新重新请求；倒计时由端侧按服务端返回的截止时间本地自走。
class OilPage extends StatefulWidget {
  const OilPage({super.key});

  @override
  State<OilPage> createState() => _OilPageState();
}

class _OilPageState extends State<OilPage> with WidgetsBindingObserver {
  late final OilController _controller;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _controller = OilController(
      ServiceLocator.instance.locate<OilRepository>(),
    );
    _controller.load();
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _controller.dispose();
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    // 后台可能挂起计时器，回到前台立刻按当前时间纠偏倒计时。
    if (state == AppLifecycleState.resumed) _controller.resumeCountdown();
  }

  Future<void> _refresh() async {
    final String? error = await _controller.refresh();
    if (!mounted || error == null) return;
    oilToast(context, error);
  }

  @override
  Widget build(BuildContext context) {
    return AppPage(
      title: '油价',
      backgroundColor: OilColors.bg,
      // 导航栏保持纯白，与浅灰页面底色区分；返回箭头由 AppPage 统一提供。
      navigationBarColor: Colors.white,
      child: ListenableBuilder(
        listenable: _controller,
        builder: (BuildContext context, Widget? _) => _buildBody(),
      ),
    );
  }

  Widget _buildBody() {
    final OilOverview? overview = _controller.overview;
    if (_controller.loading && overview == null) {
      return const StateView.loading(message: '正在获取油价…');
    }
    if (overview == null) {
      return StateView(
        type: AppStateType.error,
        title: '油价加载失败',
        message: _controller.error,
        actionLabel: '重试',
        onAction: _controller.load,
      );
    }
    return RefreshIndicator(
      onRefresh: _refresh,
      color: OilColors.primary,
      child: ListView(
        physics: const AlwaysScrollableScrollPhysics(),
        padding: const EdgeInsets.fromLTRB(
          OilSpace.pageH,
          OilSpace.gapM,
          OilSpace.pageH,
          28,
        ),
        children: <Widget>[
          OilPriceCard(overview: overview, today: _controller.now),
          const SizedBox(height: OilSpace.gapM),
          OilWindowCard(overview: overview, countdown: _controller.countdown),
          const SizedBox(height: OilSpace.gapM),
          OilPredictCard(overview: overview),
          const SizedBox(height: OilSpace.gapM),
          OilTrendCard(trend: overview.trend),
        ],
      ),
    );
  }
}
