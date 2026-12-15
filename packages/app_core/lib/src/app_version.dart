import 'package:package_info_plus/package_info_plus.dart';

/// 运行期版本信息。
///
/// 唯一真源是根 `pubspec.yaml` 的 `version:`：Flutter 在构建时
/// 会把它写入 iOS 的 `CFBundleShortVersionString` / `CFBundleVersion`，这里在启动
/// 阶段从平台包元数据读回，因此发版只需改 pubspec 一处，Dart 代码不再维护副本。
class AppVersion {
  const AppVersion._(this.version, this.buildNumber);

  /// 语义化版本
  final String version;

  /// 构建号
  final int buildNumber;

  /// 界面展示文案
  String get label => version.isEmpty ? '' : 'v$version';

  /// 平台元数据不可用时的占位值。
  static const AppVersion unknown = AppVersion._('', 0);

  /// 读取当前安装包的版本；任何异常都回落到 [unknown]，不阻断启动。
  static Future<AppVersion> load() async {
    try {
      final PackageInfo info = await PackageInfo.fromPlatform();
      return AppVersion._(
        info.version,
        int.tryParse(info.buildNumber) ?? 0,
      );
    } catch (_) {
      return unknown;
    }
  }
}
