import 'package:app_ui/app_ui.dart';
import 'package:material_ui/material_ui.dart';

import '../../data/models/soft_exam_models.dart';
import '../../utils/soft_exam_theme.dart';
import '../../utils/soft_exam_toast.dart';

/// 导航栏科目切换器：显示当前科目名，点击弹出科目列表随时切换。
///
/// 放在「学习」「练习」「工具」三个 tab 的导航栏右侧，是全局唯一的科目入口，
/// 切换后由宿主首页统一下发，所有 tab 同步生效。
///
/// 注意：这里刻意不使用 Material 按钮。iOS 分支把 actions 放进
/// [CupertinoNavigationBar.trailing]，不在 AppPage 的 Material 作用域内，
/// Material 按钮会因缺少 Material 祖先而无法响应点击。
class SeSubjectSwitcher extends StatelessWidget {
  const SeSubjectSwitcher({
    super.key,
    required this.subject,
    required this.subjects,
    required this.onSelected,
  });

  final SeSubject subject;
  final List<SeSubject> subjects;
  final ValueChanged<SeSubject> onSelected;

  Future<void> _pick(BuildContext context) async {
    if (subjects.length <= 1) {
      seToast(context, '当前仅有一个考试科目');
      return;
    }
    final SeSubject? selected = await showModalBottomSheet<SeSubject>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.white,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
      ),
      builder: (BuildContext sheetContext) => _SubjectSheet(
        current: subject,
        subjects: subjects,
      ),
    );
    if (selected == null || selected.subjectCode == subject.subjectCode) return;
    onSelected(selected);
  }

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTap: () => _pick(context),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: <Widget>[
            ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 110),
              child: Text(
                subject.subjectName,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(
                  fontSize: 15,
                  fontWeight: FontWeight.w500,
                  color: SePalette.primary,
                ),
              ),
            ),
            const Icon(
              Icons.expand_more_rounded,
              size: 18,
              color: SePalette.primary,
            ),
          ],
        ),
      ),
    );
  }
}

class _SubjectSheet extends StatelessWidget {
  const _SubjectSheet({required this.current, required this.subjects});

  final SeSubject current;
  final List<SeSubject> subjects;

  @override
  Widget build(BuildContext context) {
    return SafeArea(
      top: false,
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: <Widget>[
          Padding(
            padding: const EdgeInsets.fromLTRB(20, 16, 20, 8),
            child: Row(
              children: <Widget>[
                const Expanded(
                  child: Text(
                    '切换考试科目',
                    style: TextStyle(
                      fontSize: 17,
                      fontWeight: FontWeight.w600,
                      color: SePalette.ink,
                    ),
                  ),
                ),
                GestureDetector(
                  behavior: HitTestBehavior.opaque,
                  onTap: () => Navigator.of(context).pop(),
                  child: const Padding(
                    padding: EdgeInsets.all(4),
                    child: Icon(
                      Icons.close_rounded,
                      size: 22,
                      color: SePalette.subInk,
                    ),
                  ),
                ),
              ],
            ),
          ),
          Flexible(
            child: ListView.separated(
              shrinkWrap: true,
              padding: const EdgeInsets.fromLTRB(16, 4, 16, 20),
              itemCount: subjects.length,
              separatorBuilder: (BuildContext context, int index) =>
                  const SizedBox(height: 10),
              itemBuilder: (BuildContext context, int index) {
                final SeSubject item = subjects[index];
                final bool selected = item.subjectCode == current.subjectCode;
                return AppCard(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 14,
                    vertical: 14,
                  ),
                  onTap: () => Navigator.of(context).pop(item),
                  child: Row(
                    children: <Widget>[
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: <Widget>[
                            Text(
                              item.subjectName,
                              style: const TextStyle(
                                fontSize: 15,
                                fontWeight: FontWeight.w600,
                                color: SePalette.ink,
                              ),
                            ),
                            if (item.questionCount > 0) ...<Widget>[
                              const SizedBox(height: 4),
                              Text(
                                '题库 ${item.questionCount} 题',
                                style: const TextStyle(
                                  fontSize: 12,
                                  color: SePalette.subInk,
                                ),
                              ),
                            ],
                          ],
                        ),
                      ),
                      if (selected)
                        const Icon(
                          Icons.check_circle_rounded,
                          size: 20,
                          color: SePalette.primary,
                        ),
                    ],
                  ),
                );
              },
            ),
          ),
        ],
      ),
    );
  }
}
