import SwiftUI
import WidgetKit

/// The home screen widget, Today's setlist: the setlist opened last, with as
/// many of its first pieces as fit. Taps open the app with an encore://
/// link. In the sizes that can tell apart taps on different pieces (a small
/// widget is a single button).
@main
struct SetlistWidget: Widget {
  var body: some WidgetConfiguration {
    StaticConfiguration(kind: SetlistSummary.kind, provider: SetlistProvider()) { entry in
      SetlistWidgetView(summary: entry.summary)
    }
    .configurationDisplayName(Text("widget_setlist_name"))
    .description(Text("widget_setlist_description"))
    .supportedFamilies([.systemMedium, .systemLarge])
  }
}

struct SetlistEntry: TimelineEntry {
  let date: Date
  /// Nil before the app has run.
  let summary: SetlistSummary?
}

/// The app asks for a new timeline when the setlist changes, so each holds
/// one entry, for good.
struct SetlistProvider: TimelineProvider {
  func placeholder(in context: Context) -> SetlistEntry {
    SetlistEntry(date: Date(), summary: .sample)
  }

  func getSnapshot(in context: Context, completion: @escaping (SetlistEntry) -> Void) {
    let saved = SetlistSummary.load()
    // The widget gallery: sample pieces rather than an empty widget.
    let empty = saved?.pieces.isEmpty ?? true
    let summary = context.isPreview && empty ? SetlistSummary.sample : saved
    completion(SetlistEntry(date: Date(), summary: summary))
  }

  func getTimeline(in context: Context, completion: @escaping (Timeline<SetlistEntry>) -> Void) {
    let entry = SetlistEntry(date: Date(), summary: SetlistSummary.load())
    completion(Timeline(entries: [entry], policy: .never))
  }
}

extension SetlistSummary {
  static let setlists = URL(string: "encore://setlists")!

  /// Pieces whose titles are the same in any language.
  static let sample = SetlistSummary(
    title: NSLocalizedString("widget_setlist_name", comment: ""),
    open: setlists,
    message: nil,
    pieces: [("Canon in D", "4:30"), ("Clair de lune", "5:00"), ("Ave Maria", "3:10")].map {
      Piece(title: $0.0, length: $0.1, link: setlists)
    },
    more: ["", "", "", ""])
}
