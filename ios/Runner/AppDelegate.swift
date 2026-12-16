import Flutter
import UIKit
import UniformTypeIdentifiers

@main
@objc class AppDelegate: FlutterAppDelegate, FlutterImplicitEngineDelegate, UIDocumentPickerDelegate {
  private var filePickerResult: FlutterResult?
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
    channel.setMethodCallHandler { [weak self] call, result in
      switch call.method {
      case "getOsVersion":
        result(UIDevice.current.systemVersion)
      case "lightImpact":
        UIImpactFeedbackGenerator(style: .light).impactOccurred()
        result(nil)
      case "openFile", "exportFile":
        guard let self = self else {
          result(FlutterError(code: "file_picker_unavailable", message: nil, details: nil))
          return
        }
        self.presentFilePicker(call, result: result)
      default:
        result(FlutterMethodNotImplemented)
      }
    }
    hostChannel = channel
  }

  private func presentFilePicker(_ call: FlutterMethodCall, result: @escaping FlutterResult) {
    guard filePickerResult == nil,
      let window = UIApplication.shared.connectedScenes
        .compactMap({ $0 as? UIWindowScene })
        .filter({ $0.activationState == .foregroundActive })
        .flatMap({ $0.windows }).first(where: { $0.isKeyWindow }),
      var presenter = window.rootViewController
    else {
      result(FlutterError(code: "file_picker_unavailable", message: nil, details: nil))
      return
    }
    while let presented = presenter.presentedViewController {
      presenter = presented
    }

    let picker: UIDocumentPickerViewController
    if call.method == "exportFile" {
      guard let path = call.arguments as? String else {
        result(FlutterError(code: "invalid_file_path", message: nil, details: nil))
        return
      }
      picker = UIDocumentPickerViewController(forExporting: [URL(fileURLWithPath: path)], asCopy: true)
    } else {
      picker = UIDocumentPickerViewController(forOpeningContentTypes: [.item], asCopy: true)
    }
    filePickerResult = result
    picker.delegate = self
    presenter.present(picker, animated: true)
  }

  func documentPicker(_ controller: UIDocumentPickerViewController, didPickDocumentsAt urls: [URL]) {
    let result = filePickerResult
    filePickerResult = nil
    result?(urls.first?.path)
  }

  func documentPickerWasCancelled(_ controller: UIDocumentPickerViewController) {
    let result = filePickerResult
    filePickerResult = nil
    result?(nil)
  }
}
