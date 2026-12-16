import Flutter
import UIKit

#if canImport(app_links)
  import app_links
#endif

class SceneDelegate: FlutterSceneDelegate {
  override func scene(
    _ scene: UIScene, willConnectTo session: UISceneSession,
    options connectionOptions: UIScene.ConnectionOptions
  ) {
    super.scene(scene, willConnectTo: session, options: connectionOptions)
    // Files opened with the app come to the main window, not a score window.
    scene.activationConditions.prefersToActivateForTargetContentIdentifierPredicate =
      NSPredicate(value: true)
    IncomingFiles.shared.receive(connectionOptions.urlContexts)
  }

  override func scene(_ scene: UIScene, openURLContexts URLContexts: Set<UIOpenURLContext>) {
    super.scene(scene, openURLContexts: URLContexts)
    IncomingFiles.shared.receive(URLContexts)
  }

  override func sceneDidBecomeActive(_ scene: UIScene) {
    super.sceneDidBecomeActive(scene)
    // What the share extension left meanwhile.
    IncomingFiles.shared.collectShared()
    PencilGestures.shared.attach(to: window?.rootViewController?.view)
    // Only here: as on the desktop, score windows take no drops.
    IncomingDrop.shared.attach(to: window?.rootViewController?.view)
  }
}

/// A score window's scene (score details › New window): its own Flutter
/// engine, run from `scoreWindowMain` with the score's uid and page. The
/// engine reads the library itself and saves nothing. It tells us the
/// score and page it shows ("encore/score_window": `state`), for the
/// scene's title and to restore the scene to them; the engine, and the PDFs
/// it holds open, go when the scene disconnects.
class ScoreSceneDelegate: FlutterSceneDelegate {
  private static let engines = FlutterEngineGroup(name: "score-windows", project: nil)

  private var engine: FlutterEngine?
  private var channel: FlutterMethodChannel?
  private var uid = ""
  private var page = ""
  private var title = ""

  override func scene(
    _ scene: UIScene, willConnectTo session: UISceneSession,
    options connectionOptions: UIScene.ConnectionOptions
  ) {
    super.scene(scene, willConnectTo: session, options: connectionOptions)
    guard let windowScene = scene as? UIWindowScene else { return }
    // Files and links are for the main window (see SceneDelegate). If the system made
    // this window only to open some, it isn't needed.
    scene.activationConditions.canActivateForTargetContentIdentifierPredicate =
      NSPredicate(value: false)
    let files = IncomingFiles.shared.receive(connectionOptions.urlContexts)
    let links = Self.passOnLinks(connectionOptions.urlContexts)
    if files || links {
      ScoreWindows.showMainWindow()
      UIApplication.shared.requestSceneSessionDestruction(session, options: nil, errorHandler: nil)
      return
    }
    // Restored: what it showed last. New: what New window asked for. A
    // main window asked for from the app switcher has neither: the list.
    let activity =
      session.stateRestorationActivity
      ?? connectionOptions.userActivities.first { $0.activityType == ScoreWindows.activityType }
    let info = activity?.userInfo ?? [:]
    uid = ScoreWindows.validUid(info["uid"] as? String) ?? ""
    page = ScoreWindows.validPage(info["page"] as? String)
    title = String(((info["title"] as? String) ?? "").prefix(200))

    let options = FlutterEngineGroupOptions()
    options.entrypoint = "scoreWindowMain"
    options.entrypointArgs = [uid, page]
    let engine = Self.engines.makeEngine(with: options)
    GeneratedPluginRegistrant.register(with: engine)
    let c = FlutterMethodChannel(name: "encore/score_window", binaryMessenger: engine.binaryMessenger)
    c.setMethodCallHandler { [weak self, weak windowScene] call, result in
      guard let self else { return result(nil) }
      switch call.method {
      case "state":
        let args = call.arguments as? [String: Any] ?? [:]
        self.uid = ScoreWindows.validUid(args["uid"] as? String) ?? ""
        self.page = ScoreWindows.validPage(args["page"] as? String)
        self.title = String(((args["title"] as? String) ?? "").prefix(200))
        windowScene?.title = self.title
        result(nil)
      case "close":
        if let s = windowScene?.session {
          UIApplication.shared.requestSceneSessionDestruction(s, options: nil, errorHandler: nil)
        }
        result(nil)
      default:
        result(FlutterMethodNotImplemented)
      }
    }
    self.engine = engine
    channel = c

    let window = UIWindow(windowScene: windowScene)
    window.rootViewController = FlutterViewController(engine: engine, nibName: nil, bundle: nil)
    self.window = window
    window.makeKeyAndVisible()
    windowScene.title = title
  }

  override func scene(_ scene: UIScene, openURLContexts URLContexts: Set<UIOpenURLContext>) {
    super.scene(scene, openURLContexts: URLContexts)
    let files = IncomingFiles.shared.receive(URLContexts)
    let links = Self.passOnLinks(URLContexts)
    if files || links { ScoreWindows.showMainWindow() }
  }

  /// Hands encore:// links among [contexts] (a tap on the home screen
  /// widget) to the main window's engine: the system may send them to a
  /// score window, whose engine doesn't listen. True if there were any.
  private static func passOnLinks(_ contexts: Set<UIOpenURLContext>) -> Bool {
    #if canImport(app_links)
      let links = contexts.map { $0.url }.filter { $0.scheme?.lowercased() == "encore" }
      links.forEach { AppLinks.shared.handleLink(url: $0) }
      return !links.isEmpty
    #else
      return false
    #endif
  }

  /// Engines of closed scenes, kept until they have let go of their PDFs.
  private static var closing: [FlutterEngine] = []

  /// The scene closed: the engine lets go of its PDFs (`release`), then is
  /// destroyed; after a few seconds it is destroyed whatever happens.
  override func sceneDidDisconnect(_ scene: UIScene) {
    super.sceneDidDisconnect(scene)
    window = nil
    guard let engine, let channel else { return }
    self.engine = nil
    self.channel = nil
    channel.setMethodCallHandler(nil)
    Self.closing.append(engine)
    var done = false
    let destroy = {
      guard !done else { return }
      done = true
      Self.closing.removeAll { $0 === engine }
      engine.destroyContext()
    }
    channel.invokeMethod("release", arguments: nil) { _ in destroy() }
    DispatchQueue.main.asyncAfter(deadline: .now() + 3) { destroy() }
  }

  /// What to bring the scene back to: its score and page.
  override func stateRestorationActivity(for scene: UIScene) -> NSUserActivity? {
    let activity = NSUserActivity(activityType: ScoreWindows.activityType)
    activity.title = title
    activity.userInfo = ["uid": uid, "page": page, "title": title]
    return activity
  }
}
