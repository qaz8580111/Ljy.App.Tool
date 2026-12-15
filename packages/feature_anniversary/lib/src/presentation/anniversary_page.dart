import 'dart:async';

import 'package:app_ui/app_ui.dart';
import 'package:material_ui/material_ui.dart';

import '../data/anniversary_config.dart';
import '../domain/anniversary_countdown.dart';
import '../utils/anniversary_theme.dart';
import 'anniversary_controller.dart';
import 'widgets/anniversary_backdrop.dart';
import 'widgets/anniversary_count_card.dart';
import 'widgets/anniversary_heart_painter.dart';
import 'widgets/anniversary_hero_card.dart';

/// 纪念日页：在一起天数 + 生日 / 相恋倒计时 + 心动动画。
///
/// 纯本地计算，无任何网络请求；每秒刷新只更新文案，跨天自动重算天数。
class AnniversaryPage extends StatefulWidget {
  const AnniversaryPage({super.key});

  @override
  State<AnniversaryPage> createState() => _AnniversaryPageState();
}

class _AnniversaryPageState extends State<AnniversaryPage>
    with TickerProviderStateMixin, WidgetsBindingObserver {
  late final AnniversaryController _state;
  late final AnimationController _entrance;
  late final AnimationController _heart;
  Timer? _heartDelay;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);

    _state = AnniversaryController()..start();
    _entrance = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 720),
    )..forward();
    _heart = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 4000),
    );

    // 进入 1 秒后播放一次心跳动画，播完停在最后一帧。
    _heartDelay = Timer(const Duration(seconds: 1), () {
      if (mounted) _heart.forward(from: 0);
    });
  }

  @override
  void dispose() {
    _heartDelay?.cancel();
    WidgetsBinding.instance.removeObserver(this);
    _heart.dispose();
    _entrance.dispose();
    _state.dispose();
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    // 后台可能暂停计时器，回到前台立刻纠偏一次。
    if (state == AppLifecycleState.resumed) _state.refresh();
  }

  @override
  Widget build(BuildContext context) {
    return AppPage(
      title: '纪念日',
      backgroundColor: AnniversaryColors.bg,
      // 导航栏保持纯白，与浅灰页面底色区分；返回箭头由 AppPage 统一提供。
      navigationBarColor: Colors.white,
      child: Stack(
        children: <Widget>[
          const Positioned(
            top: 0,
            left: 0,
            right: 0,
            child: AnniversaryBackdrop(),
          ),
          Column(
            children: <Widget>[
              Expanded(
                child: SingleChildScrollView(
                  padding: const EdgeInsets.fromLTRB(
                    AnniversarySpace.pageH,
                    AnniversarySpace.pageV,
                    AnniversarySpace.pageH,
                    AnniversarySpace.gapXS,
                  ),
                  child: AnimatedBuilder(
                    animation: Listenable.merge(<Listenable>[
                      _state,
                      _entrance,
                    ]),
                    builder: (BuildContext context, Widget? _) {
                      final AnniversarySnapshot snapshot = _state.snapshot;
                      return Column(
                        children: <Widget>[
                          _entranceItem(
                            progress: _entranceSlice(0),
                            child: AnniversaryHeroCard(days: snapshot.days),
                          ),
                          const SizedBox(height: AnniversarySpace.gap),
                          _entranceItem(
                            progress: _entranceSlice(0.22),
                            child: _buildCountCards(snapshot),
                          ),
                        ],
                      );
                    },
                  ),
                ),
              ),
              _buildHeartSection(),
            ],
          ),
        ],
      ),
    );
  }

  Widget _buildCountCards(AnniversarySnapshot snapshot) {
    return IntrinsicHeight(
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: <Widget>[
          Expanded(
            child: AnniversaryCountCard(
              title: '生日',
              icon: Icons.cake_rounded,
              iconGradient: AnniversaryColors.birthdayGradient,
              countdown: snapshot.birthday,
              todayText: AnniversaryConfig.birthdayTodayText,
            ),
          ),
          const SizedBox(width: AnniversarySpace.gapS),
          Expanded(
            child: AnniversaryCountCard(
              title: '相恋',
              icon: Icons.favorite_rounded,
              iconGradient: AnniversaryColors.loveGradient,
              countdown: snapshot.love,
              todayText: AnniversaryConfig.loveTodayText,
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildHeartSection() {
    // 底部安全区由 AppPage 的 SafeArea 统一处理，这里只保留内容间距。
    return Padding(
      padding: const EdgeInsets.fromLTRB(
        AnniversarySpace.pageH,
        0,
        AnniversarySpace.pageH,
        12,
      ),
      child: SizedBox(
        height: AnniversarySize.canvasH,
        child: AnimatedBuilder(
          animation: _heart,
          builder: (BuildContext context, Widget? _) => CustomPaint(
            painter: AnniversaryHeartPainter(
              progress: _heart.value,
              signature: AnniversaryConfig.signature,
            ),
            size: Size.infinite,
          ),
        ),
      ),
    );
  }

  /// 入场动画切片：不同卡片错峰淡入上移。
  double _entranceSlice(double begin) {
    final double t = (_entrance.value - begin) / (1 - begin);
    return t.clamp(0.0, 1.0);
  }

  Widget _entranceItem({required double progress, required Widget child}) {
    final double t = Curves.easeOutCubic.transform(progress);
    return Opacity(
      opacity: t,
      child: Transform.translate(offset: Offset(0, 16 * (1 - t)), child: child),
    );
  }
}
