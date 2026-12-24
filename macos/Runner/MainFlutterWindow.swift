import Cocoa
import FlutterMacOS

class MainFlutterWindow: NSWindow {
  override func awakeFromNib() {
    let flutterViewController = FlutterViewController()
    let windowFrame = self.frame
    self.contentViewController = flutterViewController
    self.setFrame(windowFrame, display: true)
    // The reader's top bar still fits its buttons (Search and Import fold
    // into the More menu).
    self.contentMinSize = NSSize(width: 360, height: 480)

    RegisterGeneratedPlugins(registry: flutterViewController)
    // Score details › New window.
    ScoreWindows.register(messenger: flutterViewController.engine.binaryMessenger)
    AppExit.register(messenger: flutterViewController.engine.binaryMessenger)
    // Files opened with the app or dropped on this window.
    IncomingFiles.shared.register(
      with: flutterViewController.registrar(forPlugin: "IncomingFiles"), window: self)
    // Cloud backups in iCloud.
    #if ENCORE_ICLOUD
      ICloudFolder.register(messenger: flutterViewController.engine.binaryMessenger)
    #endif

    // Score windows close with the app's own window, as nothing opens it
    // again: closing the last of them quits the app.
    NotificationCenter.default.addObserver(
      forName: NSWindow.willCloseNotification, object: self, queue: nil
    ) { _ in ScoreWindows.closeAll() }

    super.awakeFromNib()
  }

  /// Closes once the app has saved what's still open.
  @objc func windowShouldClose(_ sender: NSWindow) -> Bool {
    return !AppExit.save(then: { [weak self] in if $0 { self?.close() } })
  }
}

/// Score details › New window ("encore/score_windows"): opens a score in a
/// window of its own ([ScoreWindow]), as many as asked for.
enum ScoreWindows {
  private static var channel: FlutterMethodChannel?

  /// The windows open now (a window leaves when it closes).
  static var windows: [ScoreWindow] = []

  /// Closes every score window (the main window is closing).
  static func closeAll() {
    for window in windows { window.close() }
  }

  static func register(messenger: FlutterBinaryMessenger) {
    let c = FlutterMethodChannel(name: "encore/score_windows", binaryMessenger: messenger)
    c.setMethodCallHandler { call, result in
      switch call.method {
      case "supported":
        result(true)
      case "open":
        let args = call.arguments as? [String: Any] ?? [:]
        guard let uid = validUid(args["uid"] as? String) else { return result(false) }
        let window = ScoreWindow(
          uid: uid, title: String(((args["title"] as? String) ?? "").prefix(200)),
          page: validPage(args["page"] as? String))
        result(window != nil)
      default:
        result(FlutterMethodNotImplemented)
      }
    }
    channel = c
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

/// One score window: its own Flutter engine, run from `scoreWindowMain`
/// with the score's uid and page. The engine reads the library itself and
/// saves nothing. It tells us the score showing ("encore/score_window":
/// `state`) for the window's title. Closing the window shuts the engine
/// down, which closes its PDFs.
final class ScoreWindow: NSObject, NSWindowDelegate {
  private let window: NSWindow
  private let controller: FlutterViewController
  private var channel: FlutterMethodChannel?

  init?(uid: String, title: String, page: String) {
    let project = FlutterDartProject()
    project.dartEntrypointArguments = [uid, page]
    let engine = FlutterEngine(name: "score-window", project: project, allowHeadlessExecution: false)
    guard engine.run(withEntrypoint: "scoreWindowMain") else { return nil }
    controller = FlutterViewController(engine: engine, nibName: nil, bundle: nil)
    window = NSWindow(
      contentRect: NSRect(x: 0, y: 0, width: 900, height: 1100),
      styleMask: [.titled, .closable, .miniaturizable, .resizable],
      backing: .buffered, defer: false)
    super.init()
    RegisterGeneratedPlugins(registry: controller)

    let c = FlutterMethodChannel(name: "encore/score_window", binaryMessenger: engine.binaryMessenger)
    c.setMethodCallHandler { [weak self] call, result in
      guard let self else { return result(nil) }
      switch call.method {
      case "state":
        let args = call.arguments as? [String: Any] ?? [:]
        self.show(title: args["title"] as? String)
        result(nil)
      case "close":
        self.window.performClose(nil)
        result(nil)
      default:
        result(FlutterMethodNotImplemented)
      }
    }
    channel = c

    window.contentViewController = controller
    window.isReleasedWhenClosed = false
    window.isRestorable = false
    window.delegate = self
    window.minSize = NSSize(width: 360, height: 400)
    // As tall as the screen allows, a page's shape, beside the main window.
    let screen = NSScreen.main?.visibleFrame ?? NSRect(x: 0, y: 0, width: 1280, height: 800)
    let height = min(1100, screen.height - 40)
    window.setContentSize(NSSize(width: min(height * 0.78, screen.width - 40), height: height))
    window.center()
    if let main = NSApp.mainWindow, main !== window {
      let corner = NSPoint(x: main.frame.minX, y: main.frame.maxY)
      window.setFrameTopLeftPoint(window.cascadeTopLeft(from: corner))
    }
    show(title: title)
    window.makeKeyAndOrderFront(nil)
    ScoreWindows.windows.append(self)
  }

  /// The window's title: the score's, or the app's with none.
  private func show(title: String?) {
    let t = String((title ?? "").prefix(200))
    window.title = t.isEmpty ? (Bundle.main.object(forInfoDictionaryKey: "CFBundleName") as? String ?? "") : t
  }

  private var releasing = false
  private var released = false

  func close() {
    if windowShouldClose(window) { window.close() }
  }

  /// Closing asks the engine to let go of its PDFs first (`release`), and
  /// closes once it has, or after a few seconds whatever happens.
  func windowShouldClose(_ sender: NSWindow) -> Bool {
    if released { return true }
    guard !releasing, let channel else { return channel == nil }
    releasing = true
    let close = { [weak self] in
      guard let self, !self.released else { return }
      self.released = true
      self.window.close()
    }
    channel.invokeMethod("release", arguments: nil) { _ in close() }
    DispatchQueue.main.asyncAfter(deadline: .now() + 3) { close() }
    return false
  }

  func windowWillClose(_ notification: Notification) {
    channel?.setMethodCallHandler(nil)
    channel = nil
    controller.engine.shutDownEngine()
    ScoreWindows.windows.removeAll { $0 === self }
  }
}
