import Cocoa
import FlutterMacOS

@main
class AppDelegate: FlutterAppDelegate {
  override func applicationShouldTerminateAfterLastWindowClosed(_ sender: NSApplication) -> Bool {
    return true
  }

  override func applicationSupportsSecureRestorableState(_ app: NSApplication) -> Bool {
    return true
  }

  /// Quitting saves what's still open first. Held back rather than refused:
  /// that would call off a shutdown or logout.
  /// Not left to Flutter's own way (`super`), which asks whichever engine
  /// started last, so a score window's.
  override func applicationShouldTerminate(_ sender: NSApplication)
    -> NSApplication.TerminateReply
  {
    // Logging out, restarting or shutting down ('why?' in the quit event):
    // never held up, whether or not everything could be saved.
    let ending =
      NSAppleEventManager.shared().currentAppleEvent?
      .attributeDescriptor(forKeyword: 0x7768_793F) != nil
    if AppExit.save(then: { NSApp.reply(toApplicationShouldTerminate: $0 || ending) }) {
      return .terminateLater
    }
    return .terminateNow
  }
}

/// Lets the app save what's still open before it closes
/// (lib/core/unsaved_work.dart, "encore/app_exit").
enum AppExit {
  private static var channel: FlutterMethodChannel?
  /// Whether Dart has started and answers `closing`.
  private static var ready = false
  private static var saved = false
  /// What waits for the saving under way, told whether the app may close.
  private static var waiting: [(Bool) -> Void] = []

  static func register(messenger: FlutterBinaryMessenger) {
    let c = FlutterMethodChannel(name: "encore/app_exit", binaryMessenger: messenger)
    c.setMethodCallHandler { call, result in
      switch call.method {
      case "ready":
        ready = true
        result(nil)
      case "close":
        // The user closes the app anyway, though not everything is saved.
        saved = true
        result(nil)
        if waiting.isEmpty {
          DispatchQueue.main.async { NSApp.terminate(nil) }
        } else {
          answer(true)
        }
      default:
        result(FlutterMethodNotImplemented)
      }
    }
    channel = c
  }

  private static func answer(_ mayClose: Bool) {
    let all = waiting
    waiting = []
    for close in all { close(mayClose) }
  }

  /// True if there may be something to save: [then] is called once it is
  /// (or after a while without an answer), or with false if it couldn't be
  /// and the app stays open to ask. False: close now.
  static func save(then close: @escaping (Bool) -> Void) -> Bool {
    guard ready, !saved, let channel else { return false }
    waiting.append(close)
    if waiting.count > 1 { return true }
    var answered = false
    let done = { (mayClose: Bool) in
      guard !answered, !saved else { return }
      answered = true
      saved = mayClose
      answer(mayClose)
      guard !mayClose else { return }
      // Dart asks what to do: where it can be seen.
      NSApp.activate(ignoringOtherApps: true)
      NSApp.windows.first { $0 is MainFlutterWindow }?.makeKeyAndOrderFront(nil)
    }
    channel.invokeMethod("closing", arguments: nil) { done(($0 as? Bool) ?? true) }
    DispatchQueue.main.asyncAfter(deadline: .now() + 10) { done(true) }
    return true
  }
}
