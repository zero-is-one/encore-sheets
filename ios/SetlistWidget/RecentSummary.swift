import Foundation

/// What the home screen widget shows, as the app last sent it: see
/// recent_summary.dart, which writes it. It waits in the app group's
/// folder. Built into both the app, which saves it, and the widget.
///
/// Without the app group's entitlement (docs/releasing.md) there is no
/// such folder, and nothing is ever saved.
struct RecentSummary: Decodable {
  struct Row: Decodable {
    let title: String
    let sub: String
    /// Stands in for `sub` in a narrow column.
    var short: String?
    /// How far in the score was left, in percent.
    var progress: Double?
    let link: URL
  }

  let scoresHeading: String
  let setlistsHeading: String
  let scores: [Row]
  let setlists: [Row]
  let message: String?

  /// The widget's kind, as the system knows it: the name of what it once
  /// showed. Changed, the widget would vanish from home screens it's on.
  static let kind = "SetlistWidget"

  private static var file: URL? {
    FileManager.default.containerURL(
      forSecurityApplicationGroupIdentifier: "group.com.encoresheets.encoreSheets")?
      .appendingPathComponent("recent_widget.json")
  }

  /// False when there is nowhere to save it.
  static func save(_ json: String) throws -> Bool {
    guard let file else { return false }
    try Data(json.utf8).write(to: file, options: .atomic)
    return true
  }

  /// Nil before the app has sent one.
  static func load() -> RecentSummary? {
    guard let file, let data = try? Data(contentsOf: file) else { return nil }
    return try? JSONDecoder().decode(RecentSummary.self, from: data)
  }
}
