import 'dart:io';

import 'package:app_core/app_core.dart';
import 'package:flutter_test/flutter_test.dart';

/// 版本号只维护在根 `pubspec.yaml`。
///
/// 这里只校验格式，防止写入非法值导致 iOS 构建的
/// `CFBundleShortVersionString` / `CFBundleVersion` 出错。
void main() {
  test('根 pubspec 的 version', () {
    final File file = File('pubspec.yaml');
    expect(file.existsSync(), isTrue, reason: '请在项目根目录运行测试');

    final String line = file
        .readAsLinesSync()
        .map((String value) => value.trim())
        .firstWhere(
          (String value) => value.startsWith('version:'),
          orElse: () => '',
        );
    expect(line, isNotEmpty, reason: 'pubspec.yaml 缺少 version 字段');

    final List<String> parts =
        line.substring('version:'.length).trim().split('+');
    expect(parts.length, 2, reason: '版本需形如 1.0.1+2');
    expect(parts.first.split('.').length, 3, reason: '版本号需为三段式');
    expect(int.tryParse(parts[1]), isNotNull, reason: '构建号必须为整数');
  });

  test('版本读取失败时隐藏首页版本号', () {
    expect(AppVersion.unknown.label, isEmpty);
  });
}
