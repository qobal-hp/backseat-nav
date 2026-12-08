import CoreLocation
import Flutter
import GoogleMaps
import UIKit

@main
@objc class AppDelegate: FlutterAppDelegate, FlutterImplicitEngineDelegate {
  // Asks for location at launch. permission_handler's iOS location support is
  // compiled out unless enabled per project, so the app asks natively instead.
  private let locationManager = CLLocationManager()

  override func application(
    _ application: UIApplication,
    didFinishLaunchingWithOptions launchOptions: [UIApplication.LaunchOptionsKey: Any]?
  ) -> Bool {
    GMSServices.provideAPIKey(AppDelegate.dartDefine("MAPS_API_KEY") ?? "")
    locationManager.requestWhenInUseAuthorization()
    return super.application(application, didFinishLaunchingWithOptions: launchOptions)
  }

  func didInitializeImplicitFlutterEngine(_ engineBridge: FlutterImplicitEngineBridge) {
    GeneratedPluginRegistrant.register(with: engineBridge.pluginRegistry)
  }

  /// Reads a value passed with --dart-define (exposed through Info.plist).
  static func dartDefine(_ key: String) -> String? {
    guard let raw = Bundle.main.infoDictionary?["DART_DEFINES"] as? String else { return nil }
    for item in raw.components(separatedBy: ",") {
      guard let data = Data(base64Encoded: item),
        let pair = String(data: data, encoding: .utf8)
      else { continue }
      let parts = pair.split(separator: "=", maxSplits: 1).map(String.init)
      if parts.count == 2 && parts[0] == key { return parts[1] }
    }
    return nil
  }
}
