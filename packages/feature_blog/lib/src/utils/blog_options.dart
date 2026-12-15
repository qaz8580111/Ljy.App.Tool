import '../data/models/blog_models.dart';

/// 编辑回填时，若当前分类不在下拉选项中，补一个占位项，避免 Dropdown 断言失败。
void blogEnsureOption(List<BlogTypeOption> options, int? id, String name) {
  if (id == null || id <= 0) return;
  if (options.any((BlogTypeOption option) => option.id == id)) return;
  options.add(
    BlogTypeOption(id: id, name: name.isEmpty ? '未命名（$id）' : name),
  );
}
