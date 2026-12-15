import Foundation
import UniformTypeIdentifiers

/// Where the share extension leaves files for the app: a folder in their
/// app group, one folder per share, and in it one folder per file (so two
/// files of one name both keep it). Built into both.
///
/// Without the app group's entitlement (docs/share-extension.md) there is no
/// such folder, and nothing is ever waiting.
enum ShareInbox {
  static let group = "group.com.encoresheets.encoreSheets"

  /// A share still being written; the app leaves it alone.
  private static let partial = "partial"

  private static var root: URL? {
    FileManager.default.containerURL(forSecurityApplicationGroupIdentifier: group)?
      .appendingPathComponent("ShareInbox", isDirectory: true)
  }

  /// A new folder to write a share into; [finish] hands it to the app.
  static func begin() throws -> URL {
    guard let root else { throw CocoaError(.fileNoSuchFile) }
    let batch = root.appendingPathComponent(UUID().uuidString)
      .appendingPathExtension(partial)
    try FileManager.default.createDirectory(at: batch, withIntermediateDirectories: true)
    return batch
  }

  static func finish(_ batch: URL) throws {
    try FileManager.default.moveItem(at: batch, to: batch.deletingPathExtension())
  }

  /// The finished shares, oldest first.
  static func waiting() -> [URL] {
    guard let root else { return [] }
    func date(_ url: URL) -> Date {
      (try? url.resourceValues(forKeys: [.creationDateKey]))?.creationDate ?? .distantPast
    }
    return contents(of: root)
      .filter { $0.pathExtension != partial }
      .sorted { date($0) < date($1) }
  }

  /// The files of [batch], in the order they were shared.
  static func files(in batch: URL) -> [URL] {
    contents(of: batch)
      .sorted { (Int($0.lastPathComponent) ?? 0) < (Int($1.lastPathComponent) ?? 0) }
      .flatMap { contents(of: $0) }
  }

  /// What to call the file at [url], of [type], that another app handed
  /// over as [suggested]. The importer goes by the extension, so the name
  /// always has one.
  static func name(_ suggested: String?, url: URL, type: String) -> String {
    let fallback = url.lastPathComponent
    var name = (suggested ?? fallback).replacingOccurrences(of: "/", with: "_")
    if name.isEmpty || name.hasPrefix(".") { name = fallback }
    let ext =
      url.pathExtension.isEmpty
      ? (UTType(type)?.preferredFilenameExtension ?? "") : url.pathExtension
    if !ext.isEmpty, (name as NSString).pathExtension.lowercased() != ext.lowercased() {
      name += "." + ext
    }
    return name
  }

  private static func contents(of folder: URL) -> [URL] {
    (try? FileManager.default.contentsOfDirectory(
      at: folder, includingPropertiesForKeys: [.creationDateKey])) ?? []
  }
}
