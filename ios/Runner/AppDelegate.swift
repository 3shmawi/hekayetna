import Flutter
import UIKit
import UserNotifications

@main
@objc class AppDelegate: FlutterAppDelegate {
  private var audioCompressor: AudioCompressor?

  override func application(
    _ application: UIApplication,
    didFinishLaunchingWithOptions launchOptions: [UIApplication.LaunchOptionsKey: Any]?
  ) -> Bool {
    GeneratedPluginRegistrant.register(with: self)
    // Taps on reminders reach flutter_local_notifications (spec 15). Asking
    // for permission is left to the app.
    UNUserNotificationCenter.current().delegate = self as? UNUserNotificationCenterDelegate
    // Free space for the recording low-storage guard (spec 02), and keeping
    // the on-device database out of backups (spec 12).
    if let controller = window?.rootViewController as? FlutterViewController {
      // Compresses recordings before they are sent (spec 13).
      audioCompressor = AudioCompressor(messenger: controller.binaryMessenger)
      let channel = FlutterMethodChannel(
        name: "com.mohager.hekayetna/storage",
        binaryMessenger: controller.binaryMessenger)
      channel.setMethodCallHandler { call, result in
        if call.method == "excludeFromBackup" {
          guard let path = call.arguments as? String, !path.isEmpty else {
            result(FlutterError(code: "bad_args", message: nil, details: nil))
            return
          }
          do {
            var url = URL(fileURLWithPath: path, isDirectory: true)
            try FileManager.default.createDirectory(at: url, withIntermediateDirectories: true)
            var values = URLResourceValues()
            values.isExcludedFromBackup = true
            try url.setResourceValues(values)
            result(nil)
          } catch {
            result(FlutterError(code: "unavailable", message: error.localizedDescription, details: nil))
          }
          return
        }
        guard call.method == "freeBytes" else {
          result(FlutterMethodNotImplemented)
          return
        }
        do {
          let values = try URL(fileURLWithPath: NSHomeDirectory())
            .resourceValues(forKeys: [.volumeAvailableCapacityForImportantUsageKey])
          if let bytes = values.volumeAvailableCapacityForImportantUsage {
            result(NSNumber(value: bytes))
          } else {
            result(FlutterError(code: "unavailable", message: nil, details: nil))
          }
        } catch {
          result(FlutterError(code: "unavailable", message: error.localizedDescription, details: nil))
        }
      }
    }
    return super.application(application, didFinishLaunchingWithOptions: launchOptions)
  }
}
