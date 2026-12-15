import 'package:material_ui/material_ui.dart';

import '../../data/models/mortgage_models.dart';
import '../../utils/mortgage_format.dart';
import '../../utils/mortgage_theme.dart';

/// 结果卡：大字号月供高亮 + 本期本金 / 利息拆分。
class MortgageResultCard extends StatelessWidget {
  const MortgageResultCard({super.key, required this.result, this.request});

  final MortgageResult result;

  /// 本次测算的输入，用于推导本息拆分；为空时不展示拆分。
  final MortgageRequest? request;

  @override
  Widget build(BuildContext context) {
    final MortgageBreakdown? breakdown =
        (result.monthly != null && request != null)
        ? MortgageBreakdown.of(request: request!, monthly: result.monthly!)
        : null;

    return Container(
      width: double.infinity,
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
                '计算结果',
                style: TextStyle(
                  fontSize: 15,
                  fontWeight: FontWeight.w600,
                  color: MortgageColors.textMain,
                ),
              ),
              const Spacer(),
              const _Tag(text: '等额本息'),
            ],
          ),
          const SizedBox(height: MortgageSpace.gapL),
          if (result.monthly != null) ...<Widget>[
            const Text(
              '每月还款',
              style: TextStyle(fontSize: 12, color: MortgageColors.textHint),
            ),
            const SizedBox(height: 6),
            Row(
              crossAxisAlignment: CrossAxisAlignment.baseline,
              textBaseline: TextBaseline.alphabetic,
              children: <Widget>[
                const Text(
                  '¥',
                  style: TextStyle(
                    fontSize: 17,
                    fontWeight: FontWeight.w600,
                    color: MortgageColors.primary,
                  ),
                ),
                const SizedBox(width: 3),
                Flexible(
                  child: ShaderMask(
                    blendMode: BlendMode.srcIn,
                    shaderCallback: (Rect bounds) =>
                        MortgageColors.primaryGradient.createShader(bounds),
                    child: Text(
                      mortgageFormatAmount(result.monthly!),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        fontSize: 34,
                        height: 1.1,
                        fontWeight: FontWeight.w800,
                        color: Colors.white,
                        fontFeatures: <FontFeature>[
                          FontFeature.tabularFigures(),
                        ],
                      ),
                    ),
                  ),
                ),
                const SizedBox(width: 4),
                const Text(
                  '/ 月',
                  style: TextStyle(
                    fontSize: 13,
                    fontWeight: FontWeight.w500,
                    color: MortgageColors.textHint,
                  ),
                ),
              ],
            ),
          ],
          if (breakdown != null) ...<Widget>[
            const SizedBox(height: MortgageSpace.gapM),
            const Divider(height: 1, color: MortgageColors.divider),
            const SizedBox(height: MortgageSpace.gapM),
            _Breakdown(breakdown: breakdown),
          ],
        ],
      ),
    );
  }
}

/// 本期本息拆分：两格文字 + 底部比例条。
///
/// 用「色点 + 文字」而不是图标：本金/利息是同一维度的两个数值，
/// 并排等宽比图标更能对齐比较；色点同时充当比例条的图例，无需额外说明。
class _Breakdown extends StatelessWidget {
  const _Breakdown({required this.breakdown});

  final MortgageBreakdown breakdown;

  @override
  Widget build(BuildContext context) {
    // 千分比转整数 flex，各段至少占 1‰，避免极小值被挤没。
    final int principalFlex = (breakdown.principalRatio * 1000)
        .round()
        .clamp(1, 999);

    return Column(
      children: <Widget>[
        Row(
          children: <Widget>[
            Expanded(
              child: _BreakdownCell(
                label: '本金',
                amount: breakdown.principal,
                color: MortgageColors.principal,
              ),
            ),
            const SizedBox(width: MortgageSpace.gapS),
            Expanded(
              child: _BreakdownCell(
                label: '利息',
                amount: breakdown.interest,
                color: MortgageColors.interest,
              ),
            ),
          ],
        ),
        const SizedBox(height: MortgageSpace.gapM),
        ClipRRect(
          borderRadius: BorderRadius.circular(999),
          child: SizedBox(
            height: 6,
            child: Row(
              children: <Widget>[
                Expanded(
                  flex: principalFlex,
                  child: const ColoredBox(color: MortgageColors.principal),
                ),
                Expanded(
                  flex: 1000 - principalFlex,
                  child: const ColoredBox(color: MortgageColors.interest),
                ),
              ],
            ),
          ),
        ),
      ],
    );
  }
}

class _BreakdownCell extends StatelessWidget {
  const _BreakdownCell({
    required this.label,
    required this.amount,
    required this.color,
  });

  final String label;
  final double amount;
  final Color color;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 11),
      decoration: BoxDecoration(
        color: MortgageColors.fieldBg,
        borderRadius: BorderRadius.circular(MortgageSize.radiusField),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisSize: MainAxisSize.min,
        children: <Widget>[
          Row(
            children: <Widget>[
              Container(
                width: 6,
                height: 6,
                decoration: BoxDecoration(color: color, shape: BoxShape.circle),
              ),
              const SizedBox(width: 6),
              Text(
                label,
                style: const TextStyle(
                  fontSize: 12,
                  color: MortgageColors.textHint,
                ),
              ),
            ],
          ),
          const SizedBox(height: 6),
          Text.rich(
            TextSpan(
              children: <InlineSpan>[
                TextSpan(
                  text: mortgageFormatAmount(amount),
                  style: const TextStyle(
                    fontSize: 17,
                    height: 1.2,
                    fontWeight: FontWeight.w700,
                    color: MortgageColors.textMain,
                    fontFeatures: <FontFeature>[
                      FontFeature.tabularFigures(),
                    ],
                  ),
                ),
                const TextSpan(
                  text: ' 元',
                  style: TextStyle(
                    fontSize: 11,
                    color: MortgageColors.textHint,
                  ),
                ),
              ],
            ),
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
          ),
        ],
      ),
    );
  }
}

class _Tag extends StatelessWidget {
  const _Tag({required this.text});

  final String text;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
      decoration: BoxDecoration(
        color: MortgageColors.fieldBg,
        borderRadius: BorderRadius.circular(999),
      ),
      child: Text(
        text,
        style: const TextStyle(
          fontSize: 12,
          fontWeight: FontWeight.w500,
          color: MortgageColors.textSub,
        ),
      ),
    );
  }
}
