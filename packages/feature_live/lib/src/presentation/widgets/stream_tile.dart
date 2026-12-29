import 'package:app_ui/app_ui.dart';
import 'package:material_ui/material_ui.dart';

import '../../domain/entities/live_stream.dart';
import '../../utils/live_theme.dart';

/// 单条直播源（线路）：类型、来源、探活状态与上次可用标记。
class StreamTile extends StatelessWidget {
  const StreamTile({
    super.key,
    required this.stream,
    required this.isLastGood,
    required this.onTap,
    this.badgeText,
  });

  final LiveStream stream;
  final bool isLastGood;
  final VoidCallback onTap;

  /// 角标文案，默认「上次可用」；播放页切换线路时传「当前」。
  final String? badgeText;

  Color get _kindColor => switch (stream.kind) {
    LiveStreamKind.hls => LiveColors.success,
    LiveStreamKind.flv => LiveColors.warning,
    LiveStreamKind.mp4 => LiveColors.primary,
    _ => LiveColors.textSub,
  };

  @override
  Widget build(BuildContext context) {
    final bool dead = stream.alive == false;
    return AppCard(
      margin: const EdgeInsets.only(bottom: 10),
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
      onTap: onTap,
      child: Opacity(
        opacity: dead ? 0.55 : 1,
        child: Row(
          children: <Widget>[
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 3),
              decoration: BoxDecoration(
                color: _kindColor.withValues(alpha: 0.12),
                borderRadius: BorderRadius.circular(6),
              ),
              child: Text(
                stream.kindLabel,
                style: TextStyle(
                  fontSize: 11,
                  fontWeight: FontWeight.w700,
                  color: _kindColor,
                ),
              ),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: <Widget>[
                  Row(
                    children: <Widget>[
                      Flexible(
                        child: Text(
                          stream.displayLabel,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(
                            fontSize: 14,
                            fontWeight: FontWeight.w600,
                            color: LiveColors.textMain,
                          ),
                        ),
                      ),
                      if (isLastGood) ...<Widget>[
                        const SizedBox(width: 6),
                        Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 5,
                            vertical: 2,
                          ),
                          decoration: BoxDecoration(
                            color: LiveColors.primary.withValues(alpha: 0.1),
                            borderRadius: BorderRadius.circular(5),
                          ),
                          child: Text(
                            badgeText ?? '上次可用',
                            style: const TextStyle(
                              fontSize: 10,
                              fontWeight: FontWeight.w600,
                              color: LiveColors.primary,
                            ),
                          ),
                        ),
                      ],
                    ],
                  ),
                  const SizedBox(height: 3),
                  Text(
                    <String>[
                      if (stream.host.isNotEmpty) stream.host,
                      if (stream.quality.isNotEmpty) stream.quality,
                    ].join(' · '),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                      fontSize: 12,
                      color: LiveColors.textSub,
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(width: 8),
            _AliveBadge(alive: stream.alive),
            const SizedBox(width: 8),
            Icon(
              Icons.play_circle_fill_rounded,
              size: 28,
              color: LiveColors.primary.withValues(alpha: dead ? 0.35 : 1),
            ),
          ],
        ),
      ),
    );
  }
}

class _AliveBadge extends StatelessWidget {
  const _AliveBadge({required this.alive});

  final bool? alive;

  @override
  Widget build(BuildContext context) {
    final Color color;
    final String label;
    if (alive == true) {
      color = LiveColors.success;
      label = '可用';
    } else if (alive == false) {
      color = LiveColors.danger;
      label = '失效';
    } else {
      color = LiveColors.textHint;
      label = '检测中';
    }
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: <Widget>[
        Container(
          width: 6,
          height: 6,
          decoration: BoxDecoration(color: color, shape: BoxShape.circle),
        ),
        const SizedBox(width: 4),
        Text(
          label,
          style: TextStyle(
            fontSize: 11,
            fontWeight: FontWeight.w500,
            color: color,
          ),
        ),
      ],
    );
  }
}
