import 'dart:async';

import 'package:app_ui/app_ui.dart';
import 'package:material_ui/material_ui.dart';

import '../data/files_api.dart' show FilesApi;
import '../domain/sys_file.dart';

class FileDetailPage extends StatefulWidget {
  const FileDetailPage({super.key, required this.api, required this.id});

  final FilesApi api;
  final String id;

  @override
  State<FileDetailPage> createState() => _FileDetailPageState();
}

class _FileDetailPageState extends State<FileDetailPage> {
  late Future<SysFileItem> _detail;

  Future<SysFileItem> _fetch() =>
      Future<SysFileItem>.sync(() => widget.api.detail(widget.id));

  @override
  void initState() {
    super.initState();
    _detail = _fetch();
  }

  @override
  void didUpdateWidget(covariant FileDetailPage oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.id != widget.id || oldWidget.api != widget.api) {
      _detail = _fetch();
    }
  }

  @override
  Widget build(BuildContext context) {
    return AppPage(
      title: '文件详情',
      child: FutureBuilder<SysFileItem>(
        future: _detail,
        builder: (context, snapshot) {
          if (snapshot.connectionState != ConnectionState.done) {
            return const StateView.loading(message: '加载中…');
          }
          if (snapshot.hasError) {
            return StateView(
              type: AppStateType.error,
              title: '获取文件详情失败',
              actionLabel: '重试',
              onAction: () => setState(() => _detail = _fetch()),
            );
          }
          final SysFileItem item = snapshot.requireData;
          return ListView(
            padding: const EdgeInsets.all(16),
            children: <Widget>[
              AppCard(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: <Widget>[
                    _buildField(context, '文件名称', item.fileName),
                    const Divider(height: 24),
                    _buildField(context, '文件大小', '${item.fileSize} 字节'),
                    const Divider(height: 24),
                    _buildField(context, '创建时间', item.createTime),
                    const Divider(height: 24),
                    _buildField(context, '文件 ID', item.id),
                  ],
                ),
              ),
            ],
          );
        },
      ),
    );
  }

  Widget _buildField(BuildContext context, String label, String value) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: <Widget>[
        Text(label, style: Theme.of(context).textTheme.labelMedium),
        const SizedBox(height: 4),
        SelectableText(value.isEmpty ? '—' : value),
      ],
    );
  }
}
