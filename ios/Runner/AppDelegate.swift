import Flutter
import UIKit

@main
@objc class AppDelegate: FlutterAppDelegate, FlutterImplicitEngineDelegate {
  override func application(
    _ application: UIApplication,
    didFinishLaunchingWithOptions launchOptions: [UIApplication.LaunchOptionsKey: Any]?
  ) -> Bool {
    return super.application(application, didFinishLaunchingWithOptions: launchOptions)
  }

  func didInitializeImplicitFlutterEngine(_ engineBridge: FlutterImplicitEngineBridge) {
    GeneratedPluginRegistrant.register(with: engineBridge.pluginRegistry)
    if let registrar = engineBridge.pluginRegistry.registrar(forPlugin: "ScoreWindows") {
      ScoreWindows.register(messenger: registrar.messenger())
    }
    if let registrar = engineBridge.pluginRegistry.registrar(forPlugin: "IncomingFiles") {
      IncomingFiles.shared.register(messenger: registrar.messenger())
    }
    if let registrar = engineBridge.pluginRegistry.registrar(forPlugin: "PencilGestures") {
      PencilGestures.shared.register(messenger: registrar.messenger())
    }
    if let registrar = engineBridge.pluginRegistry.registrar(forPlugin: "SetlistWidgetUpdates") {
      SetlistWidgetUpdates.register(messenger: registrar.messenger())
    }
    #if ENCORE_ICLOUD
      if let registrar = engineBridge.pluginRegistry.registrar(forPlugin: "ICloudFolder") {
        ICloudFolder.register(messenger: registrar.messenger())
      }
    #endif
  }

  /// A new scene: a score window when one was asked for. The app keeps one
  /// main window, so another one asked for (from the app switcher) opens as
  /// a score window on its score list instead of a second copy of the app.
  override func application(
    _ application: UIApplication,
    configurationForConnecting connectingSceneSession: UISceneSession,
    options: UIScene.ConnectionOptions
  ) -> UISceneConfiguration {
    let asked = options.userActivities.contains { $0.activityType == ScoreWindows.activityType }
    let score = asked || ScoreWindows.mainWindowOpen(besides: connectingSceneSession)
    return UISceneConfiguration(
      name: score ? ScoreWindows.configuration : ScoreWindows.mainConfiguration,
      sessionRole: connectingSceneSession.role)
  }
}

/// Score details › New window ("encore/score_windows"): asks the system for
/// a new scene showing a score (see ScoreSceneDelegate), where it can show
/// several (iPad).
enum ScoreWindows {
  static let activityType = "com.encoresheets.score-window"
  /// Scene configurations in Info.plist.
  static let configuration = "score"
  static let mainConfiguration = "flutter"

  private static var channel: FlutterMethodChannel?

  static func register(messenger: FlutterBinaryMessenger) {
    let c = FlutterMethodChannel(name: "encore/score_windows", binaryMessenger: messenger)
    c.setMethodCallHandler { call, result in
      switch call.method {
      case "supported":
        result(UIApplication.shared.supportsMultipleScenes)
      case "open":
        let args = call.arguments as? [String: Any] ?? [:]
        result(
          open(
            uid: args["uid"] as? String, title: args["title"] as? String,
            page: args["page"] as? String))
      default:
        result(FlutterMethodNotImplemented)
      }
    }
    channel = c
  }

  /// Asks for a scene showing score [uid] on [page]. False when it can't
  /// be asked for; the system reports a refusal later, in the log.
  static func open(uid: String?, title: String?, page: String?) -> Bool {
    guard UIApplication.shared.supportsMultipleScenes, let score = validUid(uid) else {
      return false
    }
    let activity = NSUserActivity(activityType: activityType)
    let name = String((title ?? "").prefix(200))
    activity.title = name
    activity.userInfo = ["uid": score, "page": validPage(page), "title": name]
    UIApplication.shared.requestSceneSessionActivation(
      nil, userActivity: activity, options: nil
    ) { error in
      NSLog("Encore: could not open a score window: \(error)")
    }
    return true
  }

  /// The main window is open (connected or in the background), apart from
  /// [session].
  static func mainWindowOpen(besides session: UISceneSession) -> Bool {
    UIApplication.shared.openSessions.contains {
      $0 != session && $0.configuration.name == mainConfiguration
    }
  }

  /// Brings the main window forward, or opens it again.
  static func showMainWindow() {
    let main = UIApplication.shared.openSessions.first {
      $0.configuration.name == mainConfiguration
    }
    UIApplication.shared.requestSceneSessionActivation(
      main, userActivity: nil, options: nil
    ) { error in
      NSLog("Encore: could not show the main window: \(error)")
    }
  }

  private static let uidCharacters = CharacterSet(
    charactersIn: "ABCDEFGHIJKLMNOPQRSTUVWXYZabcdefghijklmnopqrstuvwxyz0123456789._:-")

  /// A score uid as the library writes them; nil for anything else.
  static func validUid(_ s: String?) -> String? {
    guard let s, !s.isEmpty, s.count <= 128,
      s.unicodeScalars.allSatisfy({ uidCharacters.contains($0) })
    else { return nil }
    return s
  }

  /// A 0-based page number, or "" (where the score was left).
  static func validPage(_ s: String?) -> String {
    guard let s, s.count <= 6, let n = Int(s), n >= 0 else { return "" }
    return String(n)
  }
}
