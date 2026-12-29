import 'package:app_ui/app_ui.dart';
import 'package:material_ui/material_ui.dart';

import '../../domain/entities/live_match.dart';
import '../../utils/live_theme.dart';

/// 场次列表项：标题 + 开赛时间 + 来源站点。
class MatchTile extends StatelessWidget {
  const MatchTile({super.key, required this.match, required this.onTap});

  final LiveMatch match;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final List<String> metas = <String>[
      if (match.startTimeText.isNotEmpty) match.startTimeText,
      if (match.origin.isNotEmpty) match.origin,
    ];
    return AppCard(
      margin: const EdgeInsets.only(bottom: 10),
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
      onTap: onTap,
      child: Row(
        children: <Widget>[
          Container(
            width: 4,
            height: 38,
            decoration: BoxDecoration(
              color: LiveColors.primary.withValues(alpha: 0.75),
              borderRadius: BorderRadius.circular(2),
            ),
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[
                Text(
                  match.title,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    fontSize: 15,
                    fontWeight: FontWeight.w600,
                    color: LiveColors.textMain,
                    height: 1.3,
                  ),
                ),
                if (metas.isNotEmpty) ...<Widget>[
                  const SizedBox(height: 5),
                  Row(
                    children: <Widget>[
                      const Icon(
                        Icons.schedule_rounded,
                        size: 12,
                        color: LiveColors.textHint,
                      ),
                      const SizedBox(width: 4),
                      Expanded(
                        child: Text(
                          metas.join(' · '),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(
                            fontSize: 12,
                            color: LiveColors.textSub,
                          ),
                        ),
                      ),
                    ],
                  ),
                ],
              ],
            ),
          ),
          const SizedBox(width: 6),
          const Icon(
            Icons.chevron_right_rounded,
            size: 20,
            color: LiveColors.textHint,
          ),
        ],
      ),
    );
  }
}
