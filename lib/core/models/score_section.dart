/// The parts of a score that sync compares and dates separately, so edits
/// to different parts on different devices are all kept.
enum ScoreSection {
  /// The PDF itself (page edits rewrite it).
  document,

  /// Title, composer and the other fields; bookmarks, links, buttons,
  /// crops and zooms; metronome and tuner settings.
  details,

  /// Which libraries the score belongs to.
  groups,

  /// Display options of its own, from before display modes. No longer
  /// kept or compared; still named so older saves and devices read.
  display,

  /// MIDI sent when it opens, its output, and the trigger that opens it.
  midi,

  /// Ink, text and stamps on its pages.
  annotations,

  /// The linked audio track and its speed, pitch and page cues.
  audio,
}
