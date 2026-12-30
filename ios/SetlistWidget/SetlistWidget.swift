import SwiftUI
import WidgetKit

/// The home screen widget, Recently played: the scores and setlists opened
/// last, as many as fit. A tap on a row opens the app with an encore://
/// link. In the sizes that can tell apart taps on different rows (a small
/// widget is a single button).
@main
struct SetlistWidget: Widget {
  var body: some WidgetConfiguration {
    StaticConfiguration(kind: RecentSummary.kind, provider: RecentProvider()) { entry in
      SetlistWidgetView(summary: entry.summary)
    }
    .configurationDisplayName(Text("widget_recent_name"))
    .description(Text("widget_recent_description"))
    .supportedFamilies([.systemMedium, .systemLarge, .systemExtraLarge])
  }
}

struct RecentEntry: TimelineEntry {
  let date: Date
  /// Nil before the app has run.
  let summary: RecentSummary?
}

/// The app asks for a new timeline when what it shows changes, so each
/// holds one entry, for good.
struct RecentProvider: TimelineProvider {
  func placeholder(in context: Context) -> RecentEntry {
    RecentEntry(date: Date(), summary: .sample)
  }

  func getSnapshot(in context: Context, completion: @escaping (RecentEntry) -> Void) {
    let saved = RecentSummary.load()
    // The widget gallery: sample rows rather than an empty widget.
    let empty = (saved?.scores.isEmpty ?? true) && (saved?.setlists.isEmpty ?? true)
    let summary = context.isPreview && empty ? RecentSummary.sample : saved
    completion(RecentEntry(date: Date(), summary: summary))
  }

  func getTimeline(in context: Context, completion: @escaping (Timeline<RecentEntry>) -> Void) {
    let entry = RecentEntry(date: Date(), summary: RecentSummary.load())
    completion(Timeline(entries: [entry], policy: .never))
  }
}

extension RecentSummary {
  /// Names that are the same in any language.
  static let sample = RecentSummary(
    scoresHeading: NSLocalizedString("widget_recent_scores", comment: ""),
    setlistsHeading: NSLocalizedString("widget_recent_setlists", comment: ""),
    scores: [
      ("Clair de lune", "Debussy"), ("Canon in D", "Pachelbel"), ("Ave Maria", "Schubert"),
      ("Für Elise", "Beethoven"),
    ].map { Row(title: $0.0, sub: $0.1, link: setlistsLink) },
    setlists: ["Bach", "Jazz", "Mozart"].map { Row(title: $0, sub: "", link: setlistsLink) },
    message: nil)

  private static let setlistsLink = URL(string: "encore://setlists")!
}
