import Flutter
import UIKit
import UserNotifications
import WidgetKit

@main
@objc class AppDelegate: FlutterAppDelegate {
  override func application(
    _ application: UIApplication,
    didFinishLaunchingWithOptions launchOptions: [UIApplication.LaunchOptionsKey: Any]?
  ) -> Bool {
    GeneratedPluginRegistrant.register(with: self)
    UNUserNotificationCenter.current().delegate = self
    if let controller = window?.rootViewController as? FlutterViewController {
      let channel = FlutterMethodChannel(
        name: "com.riadmobile.ibadet/widget", binaryMessenger: controller.binaryMessenger
      )
      channel.setMethodCallHandler { call, result in
        guard call.method == "update", let args = call.arguments as? [String: Any],
          let bytes = try? JSONSerialization.data(withJSONObject: args) else {
          result(FlutterMethodNotImplemented)
          return
        }
        UserDefaults(suiteName: "group.com.riadmobile.ibadet")?.set(bytes, forKey: "prayer-widget")
        if #available(iOS 14.0, *) {
          WidgetCenter.shared.reloadTimelines(ofKind: "PrayerWidget")
        }
        result(nil)
      }
    }
    return super.application(application, didFinishLaunchingWithOptions: launchOptions)
  }
}
