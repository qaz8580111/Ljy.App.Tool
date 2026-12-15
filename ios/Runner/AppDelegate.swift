import Flutter
import UIKit

@main
@objc class AppDelegate: FlutterAppDelegate, FlutterImplicitEngineDelegate {
  /// 宿主级 Channel，与 Dart 侧 `HostBridge` 的 Channel 名称保持一致。
  private var hostChannel: FlutterMethodChannel?

  override func application(
    _ application: UIApplication,
    didFinishLaunchingWithOptions launchOptions: [UIApplication.LaunchOptionsKey: Any]?
  ) -> Bool {
    return super.application(application, didFinishLaunchingWithOptions: launchOptions)
  }

  func didInitializeImplicitFlutterEngine(_ engineBridge: FlutterImplicitEngineBridge) {
    GeneratedPluginRegistrant.register(with: engineBridge.pluginRegistry)

    let channel = FlutterMethodChannel(
      name: "com.ljy.app/host",
      binaryMessenger: engineBridge.applicationRegistrar.messenger()
    )
    channel.setMethodCallHandler { call, result in
      switch call.method {
      case "getOsVersion":
        result(UIDevice.current.systemVersion)
      case "lightImpact":
        UIImpactFeedbackGenerator(style: .light).impactOccurred()
        result(nil)
      default:
        result(FlutterMethodNotImplemented)
      }
    }
    hostChannel = channel
  }
}
