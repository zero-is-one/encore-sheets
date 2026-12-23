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

  /// No part of the score: dated when it was last recovered from the Trash
  /// (or a sync brought it back), so it stays although it was deleted, and
  /// nothing in it looks newly edited. Once the display options of its own;
  /// older devices still go by its date.
  display,

  /// MIDI sent when it opens, its output, and the trigger that opens it.
  midi,

  /// Ink, text and stamps on its pages.
  annotations,

  /// The linked audio track and its speed, pitch and page cues.
  audio,
}
