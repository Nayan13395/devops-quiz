import Flutter
import UIKit
import AudioToolbox

@main
@objc class AppDelegate: FlutterAppDelegate, FlutterImplicitEngineDelegate {
  override func application(
    _ application: UIApplication,
    didFinishLaunchingWithOptions launchOptions: [UIApplication.LaunchOptionsKey: Any]?
  ) -> Bool {
    return super.application(application, didFinishLaunchingWithOptions: launchOptions)
  }

  func didInitializeImplicitFlutterEngine(_ engineBridge: FlutterImplicitEngineBridge) {
    let controller = engineBridge.applicationRegistrar.messenger
    let channel = FlutterMethodChannel(
      name: "devops_quiz/game_vibration",
      binaryMessenger: controller
    )
    channel.setMethodCallHandler { call, result in
      if call.method == "vibrate" {
        AudioServicesPlaySystemSound(kSystemSoundID_Vibrate)
        result(true)
      } else {
        result(FlutterMethodNotImplemented)
      }
    }
    GeneratedPluginRegistrant.register(with: engineBridge.pluginRegistry)
  }
}
