import 'package:material_ui/material_ui.dart';

/// 表格单元格文本：单行居中，超出省略。
Widget attendanceTableCell(String text) {
  return Text(
    text,
    textAlign: TextAlign.center,
    maxLines: 1,
    overflow: TextOverflow.ellipsis,
    style: const TextStyle(fontSize: 13, color: Color(0xFF5B6270)),
  );
}

/// 简易表格卡片：等宽列头 + 分隔线行。
class AttendanceTableCard extends StatelessWidget {
  const AttendanceTableCard({
    super.key,
    required this.headers,
    required this.rows,
  });

  final List<String> headers;

  /// 每行的单元格，列数需与 [headers] 一致。
  final List<List<Widget>> rows;

  @override
  Widget build(BuildContext context) {
    return Container(
      clipBehavior: Clip.antiAlias,
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: const Color(0x0F000000)),
      ),
      child: Column(
        children: <Widget>[
          Container(
            padding: const EdgeInsets.symmetric(vertical: 11, horizontal: 4),
            decoration: const BoxDecoration(
              color: Color(0xFFF7F8FA),
              border: Border(bottom: BorderSide(color: Color(0xFFEDEFF2))),
            ),
            child: Row(
              children: <Widget>[
                for (final String header in headers)
                  Expanded(
                    child: Text(
                      header,
                      textAlign: TextAlign.center,
                      style: const TextStyle(
                        fontSize: 13,
                        fontWeight: FontWeight.w600,
                        color: Color(0xFF444B57),
                      ),
                    ),
                  ),
              ],
            ),
          ),
          for (int i = 0; i < rows.length; i++) ...<Widget>[
            if (i > 0)
              const Divider(height: 0.5, thickness: 0.5, color: Color(0xFFEDEFF2)),
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 12, horizontal: 4),
              child: Row(
                children: <Widget>[
                  for (final Widget cell in rows[i]) Expanded(child: cell),
                ],
              ),
            ),
          ],
        ],
      ),
    );
  }
}
