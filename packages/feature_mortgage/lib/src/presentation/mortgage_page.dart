import 'package:app_core/app_core.dart';
import 'package:app_ui/app_ui.dart';
import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import '../data/models/mortgage_models.dart';
import '../domain/mortgage_repository.dart';
import '../utils/mortgage_input_formatter.dart';
import '../utils/mortgage_theme.dart';
import 'mortgage_controller.dart';
import 'widgets/mortgage_backdrop.dart';
import 'widgets/mortgage_field.dart';
import 'widgets/mortgage_primary_button.dart';
import 'widgets/mortgage_result_card.dart';

/// 房贷计算页：渐变头部 + 悬浮表单卡 + 结果卡。
///
/// 所有输入校验在客户端完成（期数 / 利率为 0 会被服务端算成 NaN）。
class MortgagePage extends StatefulWidget {
  const MortgagePage({super.key});

  @override
  State<MortgagePage> createState() => _MortgagePageState();
}

class _MortgagePageState extends State<MortgagePage>
    with WidgetsBindingObserver {
  late final MortgageController _controller;
  final ScrollController _scroll = ScrollController();

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _controller = MortgageController(
      repository: ServiceLocator.instance.locate<MortgageRepository>(),
    );
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _scroll.dispose();
    _controller.dispose();
    super.dispose();
  }

  /// 回到前台时重新推导预填值：应用常驻后台跨过 22 日 00:00 也能更新。
  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) {
      _controller.refreshDefaults();
    }
  }

  Future<void> _submit() async {
    FocusScope.of(context).unfocus();
    final String? message = await _controller.submit();
    if (!mounted) return;
    if (message != null) {
      ScaffoldMessenger.of(context)
        ..hideCurrentSnackBar()
        ..showSnackBar(
          SnackBar(
            content: Text(message),
            behavior: SnackBarBehavior.floating,
            backgroundColor: MortgageColors.textMain,
            margin: const EdgeInsets.all(MortgageSpace.pageH),
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(12),
            ),
          ),
        );
      return;
    }
    if (_controller.fieldError != null) return;
    WidgetsBinding.instance.addPostFrameCallback((_) => _scrollToResult());
  }

  /// 计算成功后保证结果卡完整可见。
  void _scrollToResult() {
    if (!_scroll.hasClients) return;
    _scroll.animateTo(
      _scroll.position.maxScrollExtent,
      duration: const Duration(milliseconds: 320),
      curve: Curves.easeOutCubic,
    );
  }

  @override
  Widget build(BuildContext context) {
    final double topInset = MediaQuery.paddingOf(context).top;
    final double bottomInset = MediaQuery.paddingOf(context).bottom;

    return Scaffold(
      backgroundColor: MortgageColors.bg,
      extendBodyBehindAppBar: true,
      appBar: AppBar(
        backgroundColor: Colors.transparent,
        elevation: 0,
        scrolledUnderElevation: 0,
        centerTitle: true,
        foregroundColor: Colors.white,
        systemOverlayStyle: SystemUiOverlayStyle.light,
        // 渐变头部需要自绘返回键，统一使用 AppBackButton 保证图标一致。
        leading: const AppBackButton(color: Colors.white),
        title: const Text(
          '房贷',
          style: TextStyle(
            fontSize: 16,
            fontWeight: FontWeight.w600,
            color: Colors.white,
          ),
        ),
      ),
      body: Stack(
        children: <Widget>[
          const Positioned(
            top: 0,
            left: 0,
            right: 0,
            child: MortgageBackdrop(),
          ),
          ListView(
            controller: _scroll,
            padding: EdgeInsets.fromLTRB(
              MortgageSpace.pageH,
              topInset + kToolbarHeight + 14,
              MortgageSpace.pageH,
              bottomInset + MortgageSpace.gapXL,
            ),
            children: <Widget>[
              const _HeaderText(),
              const SizedBox(height: MortgageSpace.gapL),
              ListenableBuilder(
                listenable: _controller,
                builder: (BuildContext context, Widget? _) => _buildFormCard(),
              ),
              const SizedBox(height: MortgageSpace.gapL),
              ListenableBuilder(
                listenable: _controller,
                builder: (BuildContext context, Widget? _) =>
                    _buildResultArea(),
              ),
              const SizedBox(height: MortgageSpace.gapL),
              const Text(
                '结果按等额本息公式由服务端计算，仅供参考',
                textAlign: TextAlign.center,
                style: TextStyle(fontSize: 11, color: MortgageColors.textHint),
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _buildFormCard() {
    return Container(
      padding: const EdgeInsets.all(MortgageSpace.cardPad),
      decoration: BoxDecoration(
        color: MortgageColors.card,
        borderRadius: BorderRadius.circular(MortgageSize.radiusCard),
        boxShadow: MortgageShadows.card,
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Row(
            children: <Widget>[
              Container(
                width: 4,
                height: 16,
                decoration: BoxDecoration(
                  gradient: MortgageColors.primaryGradient,
                  borderRadius: BorderRadius.circular(2),
                ),
              ),
              const SizedBox(width: 8),
              const Text(
                '贷款信息',
                style: TextStyle(
                  fontSize: 15,
                  fontWeight: FontWeight.w600,
                  color: MortgageColors.textMain,
                ),
              ),
              const Spacer(),
              const Text(
                '等额本息',
                style: TextStyle(
                  fontSize: 11,
                  fontWeight: FontWeight.w500,
                  color: MortgageColors.primary,
                ),
              ),
            ],
          ),
          const SizedBox(height: MortgageSpace.gapL),
          MortgageField(
            label: '贷款金额',
            hint: '请输入贷款金额',
            unit: '元',
            controller: _controller.total,
            keyboardType: const TextInputType.numberWithOptions(decimal: true),
            formatter: const MortgageDecimalFormatter(),
          ),
          const SizedBox(height: MortgageSpace.gapM + 2),
          MortgageField(
            label: '还款月数',
            hint: '如 360',
            unit: '期',
            controller: _controller.month,
            formatter: const MortgageIntFormatter(),
          ),
          const SizedBox(height: MortgageSpace.gapM + 2),
          MortgageField(
            label: '贷款年利率',
            hint: '如 3.55',
            unit: '%',
            controller: _controller.yearPer,
            keyboardType: const TextInputType.numberWithOptions(decimal: true),
            formatter: const MortgageDecimalFormatter(),
            textInputAction: TextInputAction.done,
            onSubmitted: (_) => _submit(),
          ),
          AnimatedSize(
            duration: const Duration(milliseconds: 180),
            alignment: Alignment.topLeft,
            child: _controller.fieldError == null
                ? const SizedBox(width: double.infinity)
                : Padding(
                    padding: const EdgeInsets.only(top: MortgageSpace.gapM),
                    child: Row(
                      children: <Widget>[
                        const Icon(
                          Icons.error_outline_rounded,
                          size: 14,
                          color: MortgageColors.danger,
                        ),
                        const SizedBox(width: 5),
                        Expanded(
                          child: Text(
                            _controller.fieldError!,
                            style: const TextStyle(
                              fontSize: 12,
                              color: MortgageColors.danger,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
          ),
          const SizedBox(height: MortgageSpace.gapL),
          MortgagePrimaryButton(
            label: '开始计算',
            loading: _controller.loading,
            onPressed: _controller.loading ? null : _submit,
          ),
        ],
      ),
    );
  }

  Widget _buildResultArea() {
    final MortgageResult? result = _controller.result;
    return AnimatedSwitcher(
      duration: const Duration(milliseconds: 260),
      switchInCurve: Curves.easeOutCubic,
      transitionBuilder: (Widget child, Animation<double> animation) {
        return FadeTransition(
          opacity: animation,
          child: SlideTransition(
            position: Tween<Offset>(
              begin: const Offset(0, 0.06),
              end: Offset.zero,
            ).animate(animation),
            child: child,
          ),
        );
      },
      child: result == null
          ? const SizedBox(width: double.infinity)
          : MortgageResultCard(
              key: ValueKey<String>(result.raw),
              result: result,
              request: _controller.request,
            ),
    );
  }
}

/// 渐变头部文案：白色大字 + 半透明副标题。
class _HeaderText extends StatelessWidget {
  const _HeaderText();

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: <Widget>[
        const Text(
          '每月还款，一算便知',
          style: TextStyle(
            fontSize: 23,
            height: 1.25,
            fontWeight: FontWeight.w700,
            color: Colors.white,
          ),
        ),
        const SizedBox(height: 6),
        Text(
          '输入总额、期数与年利率，快速估算等额本息月供',
          style: TextStyle(
            fontSize: 13,
            height: 1.4,
            color: Colors.white.withValues(alpha: 0.85),
          ),
        ),
      ],
    );
  }
}
