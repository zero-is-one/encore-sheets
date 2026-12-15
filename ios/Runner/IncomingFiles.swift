import Flutter
import UIKit
import UniformTypeIdentifiers

/// Files other apps open with, share to or drop on this one
/// ("encore/incoming_files", see incoming_files.dart). A file opened from the Files app may only be
/// read for a moment, so each is copied to a temporary folder and kept here
/// until the app takes it, which may be before its engine runs. Files from
/// the share extension wait in the app group's inbox (ShareInbox.swift) and
/// are picked up whenever the app comes forward. Dropped ones come from
/// IncomingDrop, below.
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

  /// Files are dragged over the window, or no longer.
  fileprivate func setDragging(_ dragging: Bool) {
    channel?.invokeMethod("dragging", arguments: dragging)
  }

  /// Copies of the files are at [paths]; nil for one that couldn't be read.
  fileprivate func arrived(_ paths: [String?]) {
    DispatchQueue.main.async {
      self.waiting += paths.compactMap { $0 }
      self.failed += paths.filter { $0 == nil }.count
      self.channel?.invokeMethod("arrived", arguments: nil)
    }
  }

  /// A new folder for one file, so the file keeps its name.
  fileprivate static func destination(for name: String) throws -> URL {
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

/// Files dragged from another app beside this one and dropped on the main
/// window. Only system drags come here: those inside the app, and drawing,
/// are Flutter's own touches.
final class IncomingDrop: NSObject, UIDropInteractionDelegate {
  static let shared = IncomingDrop()

  /// What the app imports (ImportKind.importable and the backups of other
  /// apps, in lib/features/import).
  private static let importable: Set<String> = [
    "pdf", "jpg", "jpeg", "png", "tif", "tiff", "gif", "bmp", "webp", "txt",
    "cho", "chopro", "chordpro", "crd", "pro", "abc", "musicxml", "xml", "mxl",
    "mscx", "mscz", "ly", "docx", "docm", "dotx", "encorescore",
    "encoresetlist", "msb", "4sb",
  ]

  private weak var view: UIView?

  /// Takes drops anywhere on [view], once.
  func attach(to view: UIView?) {
    guard let view, view !== self.view else { return }
    view.addInteraction(UIDropInteraction(delegate: self))
    self.view = view
  }

  /// The type to ask [provider] for: one the app imports, or else any file
  /// (a recording beside its score). Dragged text and web addresses have
  /// types without a file extension, so they are no files.
  private static func fileType(of provider: NSItemProvider) -> (id: String, importable: Bool)? {
    var other: String?
    for id in provider.registeredTypeIdentifiers {
      guard let type = UTType(id), type.conforms(to: .data), !type.conforms(to: .url) else {
        continue
      }
      let extensions = (type.tags[.filenameExtension] ?? []).map { $0.lowercased() }
      if extensions.contains(where: { importable.contains($0) }) { return (id, true) }
      if other == nil, !extensions.isEmpty { other = id }
    }
    return other.map { ($0, false) }
  }

  // MARK: UIDropInteractionDelegate

  func dropInteraction(_ interaction: UIDropInteraction, canHandle session: UIDropSession) -> Bool {
    session.localDragSession == nil
      && session.items.contains { Self.fileType(of: $0.itemProvider)?.importable == true }
  }

  func dropInteraction(_ interaction: UIDropInteraction, sessionDidEnter session: UIDropSession) {
    IncomingFiles.shared.setDragging(true)
  }

  func dropInteraction(
    _ interaction: UIDropInteraction, sessionDidUpdate session: UIDropSession
  ) -> UIDropProposal {
    UIDropProposal(operation: .copy)
  }

  func dropInteraction(_ interaction: UIDropInteraction, sessionDidExit session: UIDropSession) {
    IncomingFiles.shared.setDragging(false)
  }

  func dropInteraction(_ interaction: UIDropInteraction, sessionDidEnd session: UIDropSession) {
    IncomingFiles.shared.setDragging(false)
  }

  /// Copies the files; one still in the cloud is downloaded first, with the
  /// system's own progress (and Cancel) if that takes a while.
  func dropInteraction(_ interaction: UIDropInteraction, performDrop session: UIDropSession) {
    IncomingFiles.shared.setDragging(false)
    let files = session.items.compactMap { item in
      Self.fileType(of: item.itemProvider).map { (provider: item.itemProvider, type: $0.id) }
    }
    guard !files.isEmpty else { return }
    let progress = session.progress
    let group = DispatchGroup()
    // Filled in on the main thread, in the order they were dragged.
    var paths = [String?](repeating: nil, count: files.count)
    for (i, file) in files.enumerated() {
      group.enter()
      let suggested = file.provider.suggestedName
      _ = file.provider.loadFileRepresentation(forTypeIdentifier: file.type) { url, error in
        // The file is only there until this returns.
        var copy: String?
        if let url {
          do {
            let name = ShareInbox.name(suggested, url: url, type: file.type)
            let to = try IncomingFiles.destination(for: name)
            try FileManager.default.copyItem(at: url, to: to)
            copy = to.path
          } catch {
            NSLog("Encore: could not copy a dropped file: \(error)")
          }
        } else {
          NSLog("Encore: could not load a dropped file: \(String(describing: error))")
        }
        let path = copy
        DispatchQueue.main.async {
          paths[i] = path
          group.leave()
        }
      }
    }
    group.notify(queue: .main) {
      // Cancelled: what did arrive is imported, the rest is no error.
      let arrived = progress.isCancelled ? paths.filter { $0 != nil } : paths
      if !arrived.isEmpty { IncomingFiles.shared.arrived(arrived) }
    }
  }
}
