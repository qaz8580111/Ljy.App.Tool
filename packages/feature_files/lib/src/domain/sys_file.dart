/// A file record returned by SysFile. Its decimal ID is kept as text so it
/// can be passed back unchanged, including on Web.
class SysFileItem {
  const SysFileItem({
    required this.id,
    required this.fileName,
    required this.fileSize,
    required this.createTime,
  });

  final String id;
  final String fileName;
  final int fileSize;
  final String createTime;
}

class SysFilePage {
  SysFilePage({required List<SysFileItem> rows, required this.hasMore})
    : rows = List.unmodifiable(rows);

  final List<SysFileItem> rows;
  final bool hasMore;
}
