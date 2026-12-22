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
    if AppExit.save(then: { NSApp.reply(toApplicationShouldTerminate: true) }) {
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
  /// What waits for the saving under way.
  private static var waiting: [() -> Void] = []

  static func register(messenger: FlutterBinaryMessenger) {
    let c = FlutterMethodChannel(name: "encore/app_exit", binaryMessenger: messenger)
    c.setMethodCallHandler { call, result in
      guard call.method == "ready" else { return result(FlutterMethodNotImplemented) }
      ready = true
      result(nil)
    }
    channel = c
  }

  /// True if there may be something to save: [then] is called once it is,
  /// or after a while whatever happens. False: close now.
  static func save(then close: @escaping () -> Void) -> Bool {
    guard ready, !saved, let channel else { return false }
    waiting.append(close)
    if waiting.count > 1 { return true }
    let done = {
      guard !saved else { return }
      saved = true
      let all = waiting
      waiting = []
      for close in all { close() }
    }
    channel.invokeMethod("closing", arguments: nil) { _ in done() }
    DispatchQueue.main.asyncAfter(deadline: .now() + 10) { done() }
    return true
  }
}
