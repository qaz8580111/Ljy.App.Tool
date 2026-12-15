import 'package:app_ui/app_ui.dart';
import 'package:material_ui/material_ui.dart';

import '../../data/models/blog_models.dart';
import '../../utils/blog_time.dart';

/// 列表卡片：标题、分类信息、时间，右侧可选的删除入口。
class BlogListCard extends StatelessWidget {
  const BlogListCard({
    super.key,
    required this.item,
    required this.isType,
    this.onTap,
    this.onDelete,
  });

  final BlogListItem item;
  final bool isType;
  final VoidCallback? onTap;
  final VoidCallback? onDelete;

  @override
  Widget build(BuildContext context) {
    return AppCard(
      onTap: onTap,
      padding: const EdgeInsets.fromLTRB(16, 14, 10, 14),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: <Widget>[
              Expanded(
                child: Text(
                  item.title,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    fontSize: 16,
                    fontWeight: FontWeight.w600,
                    height: 1.35,
                    color: Color(0xFF111114),
                  ),
                ),
              ),
              if (onDelete != null)
                GestureDetector(
                  behavior: HitTestBehavior.opaque,
                  onTap: onDelete,
                  child: const Padding(
                    padding: EdgeInsets.only(left: 8, top: 1, bottom: 8),
                    child: Icon(
                      Icons.delete_outline,
                      size: 19,
                      color: Color(0xFFB0B0B8),
                    ),
                  ),
                ),
            ],
          ),
          if (item.subtitle.isNotEmpty) ...<Widget>[
            const SizedBox(height: 6),
            Text(
              item.subtitle,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: const TextStyle(
                fontSize: 12,
                color: Color(0xFF7A8088),
                height: 1.3,
              ),
            ),
          ],
          if (item.time.isNotEmpty) ...<Widget>[
            const SizedBox(height: 8),
            Row(
              children: <Widget>[
                Icon(
                  isType ? Icons.sell_outlined : Icons.schedule,
                  size: 13,
                  color: const Color(0xFFA6ABB3),
                ),
                const SizedBox(width: 4),
                Text(
                  blogFormatDateTime(item.time),
                  style: const TextStyle(
                    fontSize: 12,
                    color: Color(0xFFA6ABB3),
                  ),
                ),
              ],
            ),
          ],
        ],
      ),
    );
  }
}
