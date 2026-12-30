import SwiftUI
import WidgetKit

struct SetlistWidgetView: View {
  let summary: RecentSummary?

  @Environment(\.colorScheme) private var scheme

  // Taller when the device's text is larger.
  @ScaledMetric(relativeTo: .caption2) private var headingLine: CGFloat = 16
  @ScaledMetric(relativeTo: .subheadline) private var titleLine: CGFloat = 19
  @ScaledMetric(relativeTo: .caption) private var subLine: CGFloat = 16

  private let gap: CGFloat = 8
  private var heading: CGFloat { headingLine + 4 }
  private var row: CGFloat { max(38, titleLine + subLine + 3) }

  private var colors: WidgetColors { scheme == .dark ? .dark : .light }

  var body: some View {
    GeometryReader { space in
      content(space.size)
        .frame(width: space.size.width, height: space.size.height, alignment: .topLeading)
    }
    .modifier(WidgetPaper(color: colors.background))
  }

  @ViewBuilder
  private func content(_ size: CGSize) -> some View {
    if let summary, !(summary.scores.isEmpty && summary.setlists.isEmpty) {
      let fit = fitting(summary, size)
      if fit.beside {
        let column = (size.width - 25) / 2
        HStack(alignment: .top, spacing: 12) {
          scores(summary, fit.scores, width: column).frame(width: column)
          Rectangle().fill(colors.line).frame(width: 1)
          setlists(summary, fit.setlists).frame(width: column)
        }
      } else {
        VStack(alignment: .leading, spacing: gap) {
          if fit.scores > 0 { scores(summary, fit.scores, width: size.width) }
          if fit.setlists > 0 { setlists(summary, fit.setlists) }
        }
      }
    } else {
      message
        .font(.subheadline)
        .foregroundColor(colors.quiet)
    }
  }

  /// Before the app has run, the widget's own text.
  private var message: Text {
    if let text = summary?.message { return Text(verbatim: text) }
    return Text("widget_recent_none")
  }

  private func scores(_ summary: RecentSummary, _ count: Int, width: CGFloat) -> some View {
    let narrow = width < 220
    return VStack(alignment: .leading, spacing: 0) {
      headingText(summary.scoresHeading)
      ForEach(0..<count, id: \.self) { i in
        let score = summary.scores[i]
        Link(destination: score.link) {
          HStack(spacing: 10) {
            texts(score.title, narrow ? score.short ?? score.sub : score.sub)
            if let progress = score.progress, !narrow { bar(progress / 100) }
          }
          .frame(height: row)
          .contentShape(Rectangle())
        }
      }
    }
  }

  private func setlists(_ summary: RecentSummary, _ count: Int) -> some View {
    VStack(alignment: .leading, spacing: 0) {
      headingText(summary.setlistsHeading)
      ForEach(0..<count, id: \.self) { i in
        let setlist = summary.setlists[i]
        Link(destination: setlist.link) {
          HStack(spacing: 10) {
            Image(systemName: "music.note.list")
              .font(.system(size: 13))
              .foregroundColor(colors.setlist)
              .frame(width: 28, height: 28)
              .background(RoundedRectangle(cornerRadius: 8).fill(colors.setlist.opacity(0.14)))
              .accessibilityHidden(true)
            texts(setlist.title, setlist.sub)
          }
          .frame(height: row)
          .contentShape(Rectangle())
        }
      }
    }
  }

  private func headingText(_ text: String) -> some View {
    Text(verbatim: text)
      .textCase(.uppercase)
      .font(.caption2.weight(.semibold))
      .foregroundColor(colors.quiet)
      .lineLimit(1)
      .frame(height: heading, alignment: .top)
  }

  private func texts(_ title: String, _ sub: String) -> some View {
    VStack(alignment: .leading, spacing: 1) {
      Text(verbatim: title)
        .font(.subheadline.weight(.medium))
        .foregroundColor(colors.text)
        .lineLimit(1)
      if !sub.isEmpty {
        Text(verbatim: sub)
          .font(.caption)
          .foregroundColor(colors.quiet)
          .lineLimit(1)
      }
    }
    .frame(maxWidth: .infinity, alignment: .leading)
  }

  /// How far into a score it was left.
  private func bar(_ fraction: Double) -> some View {
    ZStack(alignment: .leading) {
      Capsule().fill(colors.track)
      Capsule().fill(colors.text).frame(width: 40 * CGFloat(min(max(fraction, 0), 1)))
    }
    .frame(width: 40, height: 4)
    .accessibilityHidden(true)
  }

  /// What fits in [size]: scores over setlists when it's tall, else side by
  /// side. A list on its own gets all of it.
  private func fitting(_ summary: RecentSummary, _ size: CGSize)
    -> (scores: Int, setlists: Int, beside: Bool)
  {
    let scores = summary.scores.count
    let setlists = summary.setlists.count
    // At least one row, however large the text.
    let column = max(1, Int((size.height - heading) / row))
    if scores == 0 || setlists == 0 {
      return (min(scores, column), min(setlists, column), false)
    }
    let rows = Int((size.height - 2 * heading - gap) / row)
    if size.width < 480, rows >= 4 {
      let some = min(setlists, max(1, rows / 3))
      let first = min(scores, rows - some)
      return (first, min(setlists, rows - first), false)
    }
    return (min(scores, column), min(setlists, column), true)
  }
}

/// Paper and ink, from lib/core/theme/encore_colors.dart.
private struct WidgetColors {
  let background: Color
  let line: Color
  let track: Color
  let text: Color
  let quiet: Color
  let setlist: Color

  private static let ink = Color(red: 0x15 / 255, green: 0x16 / 255, blue: 0x1B / 255)

  static let light = WidgetColors(
    background: Color(red: 0xFD / 255, green: 0xFC / 255, blue: 0xF8 / 255),
    line: ink.opacity(0.12), track: ink.opacity(0.14), text: ink, quiet: ink.opacity(0.65),
    setlist: Color(red: 0x6B / 255, green: 0x4F / 255, blue: 0xB3 / 255))

  static let dark = WidgetColors(
    background: ink,
    line: .white.opacity(0.12), track: .white.opacity(0.18), text: .white.opacity(0.87),
    quiet: .white.opacity(0.66),
    setlist: Color(red: 0xB7 / 255, green: 0x9C / 255, blue: 0xFF / 255))
}

/// The widget's background. From iOS 17 the system draws it, and adds the
/// margins.
private struct WidgetPaper: ViewModifier {
  let color: Color

  func body(content: Content) -> some View {
    if #available(iOS 17.0, *) {
      content.containerBackground(for: .widget) { color }
    } else {
      content.padding(14).background(color)
    }
  }
}
