import Foundation

/// What the home screen widget shows, as the app last sent it: see
/// setlist_summary.dart, which writes it. It waits in the app group's
/// folder. Built into both the app, which saves it, and the widget.
///
/// Without the app group's entitlement (docs/setlist-widget.md) there is no
/// such folder, and nothing is ever saved.
struct SetlistSummary: Decodable {
  struct Piece: Decodable {
    let title: String
    let length: String?
    let link: URL
  }

  let title: String
  let open: URL
  let message: String?
  let pieces: [Piece]
  /// The line under the pieces when the first n show, at n.
  let more: [String]

  /// The widget's kind, as the system knows it.
  static let kind = "SetlistWidget"

  private static var file: URL? {
    FileManager.default.containerURL(
      forSecurityApplicationGroupIdentifier: "group.com.encoresheets.encoreSheets")?
      .appendingPathComponent("setlist_widget.json")
  }

  /// False when there is nowhere to save it.
  static func save(_ json: String) throws -> Bool {
    guard let file else { return false }
    try Data(json.utf8).write(to: file, options: .atomic)
    return true
  }

  /// Nil before the app has sent one.
  static func load() -> SetlistSummary? {
    guard let file, let data = try? Data(contentsOf: file) else { return nil }
    return try? JSONDecoder().decode(SetlistSummary.self, from: data)
  }
}
