import Flutter
import UIKit
import UserNotifications

@main
@objc class AppDelegate: FlutterAppDelegate {
  override func application(
    _ application: UIApplication,
    didFinishLaunchingWithOptions launchOptions: [UIApplication.LaunchOptionsKey: Any]?
  ) -> Bool {
    GeneratedPluginRegistrant.register(with: self)
    if let controller = window?.rootViewController as? FlutterViewController {
      let channel = FlutterMethodChannel(name: "hebat/notification-permission", binaryMessenger: controller.binaryMessenger)
      channel.setMethodCallHandler { call, result in
        let center = UNUserNotificationCenter.current()
        func readPermission() {
          center.getNotificationSettings { settings in
            let status: String
            switch settings.authorizationStatus {
            case .authorized, .provisional: status = "permitted"
            case .denied: status = "denied"
            default: status = "unknown"
            }
            DispatchQueue.main.async { result(status) }
          }
        }
        if call.method == "read" { readPermission() }
        else if call.method == "request" {
          center.requestAuthorization(options: [.alert, .badge, .sound]) { _, _ in readPermission() }
        } else { result(FlutterMethodNotImplemented) }
      }
    }
    return super.application(application, didFinishLaunchingWithOptions: launchOptions)
  }
}
