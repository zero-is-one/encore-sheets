import Cocoa
import FlutterMacOS

/// Files opened with the app (Finder › Open With, or dropped on its Dock
/// icon) or dropped on the main window ("encore/incoming_files", see
/// incoming_files.dart). Kept until the app takes them, which may be before
/// it has started. The sandbox lets the app read such files until it quits,
/// so they are read where they are; nothing is copied.
final class IncomingFiles: NSObject, FlutterAppLifecycleDelegate {
  static let shared = IncomingFiles()

  private var channel: FlutterMethodChannel?
  private weak var window: NSWindow?
  private var waiting: [String] = []

  func register(with registrar: FlutterPluginRegistrar, window: NSWindow) {
    self.window = window
    let c = FlutterMethodChannel(
      name: "encore/incoming_files", binaryMessenger: registrar.messenger)
    c.setMethodCallHandler { [weak self] call, result in
      guard let self else { return result(nil) }
      switch call.method {
      case "take":
        result(["files": self.waiting, "failed": 0] as [String: Any])
        self.waiting = []
      case "done":
        // They are the user's own files, not copies: nothing to remove.
        result(nil)
      default:
        result(FlutterMethodNotImplemented)
      }
    }
    channel = c
    registrar.addApplicationDelegate(self)
    window.registerForDraggedTypes([.fileURL])
  }

  /// Opened with the app. Links are left to the link plugin.
  func handleOpen(_ urls: [URL]) -> Bool {
    let files = urls.filter { $0.isFileURL }
    guard !files.isEmpty else { return false }
    receive(files)
    return files.count == urls.count
  }

  func receive(_ files: [URL]) {
    waiting += files.map { $0.path }
    channel?.invokeMethod("arrived", arguments: nil)
    NSApp.activate(ignoringOtherApps: true)
    window?.makeKeyAndOrderFront(nil)
  }

  func setDragging(_ dragging: Bool) {
    channel?.invokeMethod("dragging", arguments: dragging)
  }

  static func files(in drag: NSDraggingInfo) -> [URL] {
    let found = drag.draggingPasteboard.readObjects(
      forClasses: [NSURL.self], options: [.urlReadingFileURLsOnly: true])
    return found as? [URL] ?? []
  }
}

/// Files dragged over the main window. Flutter's view takes no drags, so
/// they reach the window.
extension MainFlutterWindow {
  @objc func draggingEntered(_ sender: NSDraggingInfo) -> NSDragOperation {
    guard !IncomingFiles.files(in: sender).isEmpty else { return [] }
    IncomingFiles.shared.setDragging(true)
    return .copy
  }

  @objc func draggingExited(_ sender: NSDraggingInfo?) {
    IncomingFiles.shared.setDragging(false)
  }

  @objc func draggingEnded(_ sender: NSDraggingInfo) {
    IncomingFiles.shared.setDragging(false)
  }

  @objc func performDragOperation(_ sender: NSDraggingInfo) -> Bool {
    let files = IncomingFiles.files(in: sender)
    guard !files.isEmpty else { return false }
    IncomingFiles.shared.receive(files)
    return true
  }
}
