import Flutter
import UIKit

/// Files other apps open with or share to this one ("encore/incoming_files",
/// see incoming_files.dart). A file opened from the Files app may only be
/// read for a moment, so each is copied to a temporary folder and kept here
/// until the app takes it, which may be before its engine runs. Files from
/// the share extension wait in the app group's inbox (ShareInbox.swift) and
/// are picked up whenever the app comes forward.
///
/// All state is touched on the main thread only.
final class IncomingFiles {
  static let shared = IncomingFiles()

  private var channel: FlutterMethodChannel?
  private var waiting: [String] = []
  private var failed = 0
  private let queue = DispatchQueue(label: "com.encoresheets.incoming-files")

  private static let inbox = FileManager.default.temporaryDirectory
    .appendingPathComponent("incoming", isDirectory: true)

  private init() {
    // Copies an earlier run left behind.
    queue.async { try? FileManager.default.removeItem(at: Self.inbox) }
  }

  func register(messenger: FlutterBinaryMessenger) {
    let c = FlutterMethodChannel(name: "encore/incoming_files", binaryMessenger: messenger)
    c.setMethodCallHandler { [weak self] call, result in
      guard let self else { return result(nil) }
      switch call.method {
      case "take":
        result(["files": self.waiting, "failed": self.failed])
        self.waiting = []
        self.failed = 0
      case "done":
        self.remove(call.arguments as? [String] ?? [])
        result(nil)
      default:
        result(FlutterMethodNotImplemented)
      }
    }
    channel = c
  }

  /// Takes the files among [contexts]; links are the link plugin's. True if
  /// there were any.
  @discardableResult
  func receive(_ contexts: Set<UIOpenURLContext>) -> Bool {
    let files = contexts.map { $0.url }.filter { $0.isFileURL }
    guard !files.isEmpty else { return false }
    queue.async {
      let copies = files.map { Self.copy($0) }
      self.arrived(copies)
    }
    return true
  }

  /// Takes what the share extension left, if anything.
  func collectShared() {
    queue.async {
      let shared = ShareInbox.waiting()
      guard !shared.isEmpty else { return }
      var moved: [String?] = []
      for batch in shared {
        moved += ShareInbox.files(in: batch).map { Self.move($0) }
        try? FileManager.default.removeItem(at: batch)
      }
      self.arrived(moved)
    }
  }

  private func arrived(_ paths: [String?]) {
    DispatchQueue.main.async {
      self.waiting += paths.compactMap { $0 }
      self.failed += paths.filter { $0 == nil }.count
      self.channel?.invokeMethod("arrived", arguments: nil)
    }
  }

  /// A new folder for one file, so the file keeps its name.
  private static func destination(for name: String) throws -> URL {
    let dir = inbox.appendingPathComponent(UUID().uuidString, isDirectory: true)
    try FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true)
    return dir.appendingPathComponent(name)
  }

  private static func move(_ url: URL) -> String? {
    do {
      let to = try destination(for: url.lastPathComponent)
      try FileManager.default.moveItem(at: url, to: to)
      return to.path
    } catch {
      NSLog("Encore: could not take a shared file: \(error)")
      return nil
    }
  }

  private static func copy(_ url: URL) -> String? {
    let scoped = url.startAccessingSecurityScopedResource()
    defer { if scoped { url.stopAccessingSecurityScopedResource() } }
    var path: String?
    var failure: NSError?
    // Coordinated: a file in iCloud is downloaded first.
    NSFileCoordinator().coordinate(readingItemAt: url, options: [], error: &failure) { readable in
      do {
        let to = try destination(for: url.lastPathComponent)
        try FileManager.default.copyItem(at: readable, to: to)
        path = to.path
      } catch {
        NSLog("Encore: could not copy an opened file: \(error)")
      }
    }
    if let failure { NSLog("Encore: could not read an opened file: \(failure)") }
    if path != nil { removeFromSystemInbox(url) }
    return path
  }

  /// Files sent as a copy land in Documents/Inbox, which is ours to clear
  /// (and shows in the Files app). Anything else is the user's own file.
  private static func removeFromSystemInbox(_ url: URL) {
    guard
      let documents = FileManager.default.urls(for: .documentDirectory, in: .userDomainMask).first
    else { return }
    let inbox = documents.appendingPathComponent("Inbox", isDirectory: true)
    let parent = url.deletingLastPathComponent()
    if parent.resolvingSymlinksInPath().path == inbox.resolvingSymlinksInPath().path {
      try? FileManager.default.removeItem(at: url)
    }
  }

  /// Removes the copies at [paths], and nothing that isn't one.
  private func remove(_ paths: [String]) {
    queue.async {
      let inbox = Self.inbox.resolvingSymlinksInPath().path
      for path in paths {
        let dir = URL(fileURLWithPath: path).deletingLastPathComponent().resolvingSymlinksInPath()
        if dir.deletingLastPathComponent().path == inbox {
          try? FileManager.default.removeItem(at: dir)
        }
      }
    }
  }
}
