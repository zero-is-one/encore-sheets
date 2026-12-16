import SwiftUI
import WidgetKit

struct SetlistWidgetView: View {
  let summary: SetlistSummary?

  @Environment(\.colorScheme) private var scheme

  // Taller when the device's text is larger.
  @ScaledMetric(relativeTo: .title3) private var titleLine: CGFloat = 26
  @ScaledMetric(relativeTo: .subheadline) private var pieceLine: CGFloat = 20
  @ScaledMetric(relativeTo: .footnote) private var moreLine: CGFloat = 18

  private let gap: CGFloat = 4
  private var header: CGFloat { max(28, titleLine) }
  private var row: CGFloat { max(32, pieceLine + 8) }

  private var colors: WidgetColors { scheme == .dark ? .dark : .light }

  var body: some View {
    GeometryReader { space in
      content(height: space.size.height)
    }
    .widgetURL(summary?.open ?? SetlistSummary.setlists)
    .modifier(WidgetPaper(color: colors.background))
  }

  private func content(height: CGFloat) -> some View {
    let pieces = summary?.pieces ?? []
    let fit = fitting(height: height)
    let more = fit.more ? (summary?.more ?? []) : []
    return VStack(alignment: .leading, spacing: gap) {
      HStack(spacing: 8) {
        title
          .font(.system(.title3, design: .serif))
          .foregroundColor(colors.text)
          .lineLimit(1)
        Spacer(minLength: 0)
        Image(systemName: "music.note.list")
          .font(.subheadline)
          .foregroundColor(colors.mark)
          .accessibilityHidden(true)
      }
      .padding(.horizontal, 4)
      .frame(height: header)

      ForEach(0..<fit.pieces, id: \.self) { i in
        Link(destination: pieces[i].link) { pieceRow(pieces[i]) }
      }
      if more.indices.contains(fit.pieces), !more[fit.pieces].isEmpty {
        Text(verbatim: more[fit.pieces])
          .font(.footnote)
          .foregroundColor(colors.quiet)
          .lineLimit(1)
          .padding(.horizontal, 10)
          .frame(height: moreLine)
      }
      if pieces.isEmpty {
        message
          .font(.subheadline)
          .foregroundColor(colors.quiet)
          .padding(.horizontal, 4)
      }
      Spacer(minLength: 0)
    }
    .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
  }

  /// The setlist's name; before the app has run, the widget's own.
  private var title: Text {
    if let summary { return Text(verbatim: summary.title) }
    return Text("widget_setlist_name")
  }

  private var message: Text {
    if let summary { return Text(verbatim: summary.message ?? "") }
    return Text("widget_setlist_none")
  }

  private func pieceRow(_ piece: SetlistSummary.Piece) -> some View {
    HStack(spacing: 10) {
      // No length: a slot with no score yet.
      Text(verbatim: piece.title)
        .font(.subheadline)
        .foregroundColor(piece.length == nil ? colors.quiet : colors.text)
        .lineLimit(1)
      Spacer(minLength: 0)
      if let length = piece.length {
        Text(verbatim: length)
          .font(.footnote.monospacedDigit())
          .foregroundColor(colors.quiet)
          .lineLimit(1)
          .fixedSize()
      }
    }
    .padding(.horizontal, 10)
    .frame(maxWidth: .infinity)
    .frame(height: row)
    .background(RoundedRectangle(cornerRadius: 9).fill(colors.row))
  }

  /// How many pieces fit in [height], and whether the line saying how many
  /// more there are fits under them.
  private func fitting(height: CGFloat) -> (pieces: Int, more: Bool) {
    guard let summary, !summary.pieces.isEmpty else { return (0, false) }
    let count = summary.pieces.count
    let room = height - header
    let all = Int(room / (row + gap))
    if all >= count, summary.more.last?.isEmpty ?? true { return (count, false) }
    let withMore = Int((room - moreLine - gap) / (row + gap))
    // Very large text: one piece says more than a count of them.
    if withMore < 1 { return (1, false) }
    return (min(withMore, count), true)
  }
}

/// Paper and ink, from lib/core/theme/encore_colors.dart.
private struct WidgetColors {
  let background: Color
  let row: Color
  let text: Color
  let quiet: Color
  let mark: Color

  private static let ink = Color(red: 0x15 / 255, green: 0x16 / 255, blue: 0x1B / 255)

  static let light = WidgetColors(
    background: Color(red: 0xFD / 255, green: 0xFC / 255, blue: 0xF8 / 255),
    row: ink.opacity(0.06), text: ink, quiet: ink.opacity(0.65),
    mark: Color(red: 0x8F / 255, green: 0x5F / 255, blue: 0))

  static let dark = WidgetColors(
    background: ink,
    row: .white.opacity(0.08), text: .white.opacity(0.87), quiet: .white.opacity(0.66),
    mark: Color(red: 0xF5 / 255, green: 0xB8 / 255, blue: 0x41 / 255))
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
