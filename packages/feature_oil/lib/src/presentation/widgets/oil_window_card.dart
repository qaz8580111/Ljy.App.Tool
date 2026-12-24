import 'package:app_ui/app_ui.dart';
import 'package:material_ui/material_ui.dart';

import '../../data/models/oil_models.dart';
import '../../domain/oil_countdown.dart';
import '../../utils/oil_format.dart';
import '../../utils/oil_theme.dart';

/// 调价窗口卡：下一轮窗口日期 + 端侧本地倒计时。
class OilWindowCard extends StatelessWidget {
  const OilWindowCard({
    super.key,
    required this.overview,
    required this.countdown,
  });

  final OilOverview overview;
  final OilCountdown? countdown;

  @override
  Widget build(BuildContext context) {
    return AppCard(
      padding: const EdgeInsets.all(OilSpace.cardPad),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Row(
            children: <Widget>[
              const Text(
                '下次调价窗口',
                style: TextStyle(fontSize: 13, color: OilColors.textSub),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Text(
                  oilWindowLabel(overview),
                  textAlign: TextAlign.right,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    fontSize: 15,
                    fontWeight: FontWeight.w600,
                    color: OilColors.textMain,
                  ),
                ),
              ),
            ],
          ),
          const Padding(
            padding: EdgeInsets.symmetric(vertical: 14),
            child: Divider(height: 1, color: OilColors.divider),
          ),
          Row(
            children: <Widget>[
              const Text(
                '距离调价还有',
                style: TextStyle(fontSize: 13, color: OilColors.textSub),
              ),
              const SizedBox(width: 10),
              Expanded(child: _CountdownText(countdown: countdown)),
              const SizedBox(width: 6),
              const Icon(
                Icons.schedule_rounded,
                size: 16,
                color: OilColors.primary,
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class _CountdownText extends StatelessWidget {
  const _CountdownText({required this.countdown});

  final OilCountdown? countdown;

  static const TextStyle _number = TextStyle(
    fontSize: 17,
    fontWeight: FontWeight.w700,
    color: OilColors.primary,
    height: 1.2,
  );

  static const TextStyle _unit = TextStyle(
    fontSize: 12,
    color: OilColors.textSub,
    height: 1.2,
  );

  @override
  Widget build(BuildContext context) {
    final OilCountdown? value = countdown;
    if (value == null) {
      return const Text(
        '--',
        style: TextStyle(fontSize: 15, color: OilColors.textHint),
      );
    }
    if (value.expired) {
      return const Text(
        '调价窗口已到',
        style: TextStyle(
          fontSize: 15,
          fontWeight: FontWeight.w600,
          color: OilColors.primary,
        ),
      );
    }
    return Semantics(
      label: '距离调价还有 ${value.label}',
      child: ExcludeSemantics(
        child: Text.rich(
          TextSpan(
            children: <InlineSpan>[
              TextSpan(text: '${value.days}', style: _number),
              const TextSpan(text: ' 天 ', style: _unit),
              TextSpan(text: '${value.hours}', style: _number),
              const TextSpan(text: ' 小时 ', style: _unit),
              TextSpan(text: '${value.minutes}', style: _number),
              const TextSpan(text: ' 分', style: _unit),
            ],
          ),
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
        ),
      ),
    );
  }
}
