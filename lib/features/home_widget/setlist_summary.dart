import '../../core/l10n/l10n.dart';
import '../../core/sample_data/sample_library.dart';
import '../links/encore_link.dart';
import '../reader/score_details/details_properties.dart' show formatLength;

/// The most pieces the widget is sent. However big it is, it has no room
/// for more.
const widgetPieces = 12;

/// What the home screen widget (Today's setlist) shows, as JSON. The widget
/// runs without Flutter, so this holds all its text, in the app's language,
/// and the link each part opens:
///
/// - `title`: the name of the setlist opened last, and `open`, the link to
///   where it was left. With no setlist, the widget's own name and the link
///   to the Setlists list.
/// - `message`: shown in place of the pieces when there are none, else null.
/// - `pieces`: the first [widgetPieces], each with its `title`, `length`
///   (null for a slot with no score yet) and `link`.
/// - `more`: what to say under the pieces when only the first n fit, at
///   index n; empty when that's all of them.
///
/// Read by SetlistSummary.kt on Android and SetlistSummary.swift on iPad.
Map<String, Object?> setlistSummary(Library library, AppLocalizations l10n) {
  final setlist = library.lastSetlist;
  if (setlist == null) {
    return {
      'title': l10n.widgetSetlistName,
      'open': '${SetlistsLink.uri}',
      'message': l10n.widgetSetlistNone,
      'pieces': const <Object?>[],
      'more': const [''],
    };
  }
  final id = setlist.uid.isEmpty ? setlist.id : setlist.uid;
  final entries = setlist.availableEntries;
  // Nothing in it to open: the list, where it can be edited.
  final open = entries.isEmpty
      ? '${SetlistsLink.uri}'
      : _leftAt(id, entries, library.lastPosition - 1);

  final scores = {for (final e in entries) e.slot: e.score};
  final pieces = <Map<String, Object?>>[];
  var total = 0;
  var slot = 0;
  for (final e in setlist.runningOrder) {
    final Map<String, Object?> piece;
    if (e.slot case final empty?) {
      piece = {
        'title': empty.note.isEmpty ? l10n.setlistMissingScore : empty.note,
        'length': null,
        'link': open,
      };
    } else {
      final at = slot++;
      final score = scores[at];
      if (score == null) continue;
      piece = {
        'title': score.title,
        // Not set: empty, as null is a slot with no score yet.
        'length': switch (score.seconds) {
          final seconds? => formatLength(seconds),
          null => '',
        },
        'link': '${SetlistLink(id, piece: score.uid, slot: at).uri}',
      };
    }
    if (total++ < widgetPieces) pieces.add(piece);
  }
  return {
    'title': setlist.name,
    'open': open,
    'message': pieces.isEmpty ? l10n.widgetSetlistEmpty : null,
    'pieces': pieces,
    'more': [
      for (var shown = 0; shown <= pieces.length; shown++)
        shown == total ? '' : l10n.widgetSetlistMore(total - shown),
    ],
  };
}

/// The link to setlist [id] at the piece it was left on, in [slot] or the
/// closest one after it.
String _leftAt(String id, List<({int slot, Score score})> entries, int slot) {
  final at = entries.firstWhere(
    (e) => e.slot >= slot,
    orElse: () => entries.last,
  );
  return '${SetlistLink(id, piece: at.score.uid, slot: at.slot).uri}';
}
