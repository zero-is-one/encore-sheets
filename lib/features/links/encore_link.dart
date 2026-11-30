import '../../core/sample_data/sample_library.dart';

/// An `encore://` link the app opens: what Share › Copy link copies
/// (`encore://score/<id>`, `encore://setlist/<id>`, see share_formats.dart).
///
/// Ids are this device's library ids for now; once scores and setlists
/// carry permanent sync ids, links can move to those.
sealed class EncoreLink {
  const EncoreLink();

  /// The link in [uri], or null when it isn't one the app opens (another
  /// scheme, an ensemble invite, a malformed id).
  static EncoreLink? parse(Uri uri) {
    if (uri.scheme.toLowerCase() != 'encore') return null;
    // encore://score/12: "score" is the host. Also accept encore:score/12.
    final parts = [
      if (uri.host.isNotEmpty) uri.host,
      ...uri.pathSegments.where((s) => s.isNotEmpty),
    ];
    if (parts.length != 2) return null;
    final id = parts[1];
    return switch (parts[0].toLowerCase()) {
      'score' => switch (int.tryParse(id)) {
        final n? => ScoreLink(n),
        null => null,
      },
      'setlist' => SetlistLink(id),
      _ => null,
    };
  }
}

final class ScoreLink extends EncoreLink {
  const ScoreLink(this.id);
  final int id;

  @override
  bool operator ==(Object other) => other is ScoreLink && other.id == id;

  @override
  int get hashCode => id.hashCode;
}

final class SetlistLink extends EncoreLink {
  const SetlistLink(this.id);
  final String id;

  @override
  bool operator ==(Object other) => other is SetlistLink && other.id == id;

  @override
  int get hashCode => id.hashCode;
}

/// Where a link leads: a score to read, from a setlist when one is given;
/// or, when the library hasn't got it, [missing] to tell the reader.
typedef LinkTarget = ({Score? score, Setlist? setlist, String? missing});

/// Looks [link] up in [library]. A score in the Trash counts as missing; a
/// setlist opens at its current piece when it's playing, else its first.
LinkTarget resolveLink(EncoreLink link, Library library) {
  switch (link) {
    case ScoreLink(:final id):
      final score = library.scores.where((s) => s.id == id).firstOrNull;
      return score == null
          ? (
              score: null,
              setlist: null,
              missing: 'That score isn\'t in this library',
            )
          : (score: score, setlist: null, missing: null);
    case SetlistLink(:final id):
      final setlist = library.setlistById(id);
      final scores = setlist?.scores ?? const <Score>[];
      if (setlist == null) {
        return (
          score: null,
          setlist: null,
          missing: 'That setlist isn\'t in this library',
        );
      }
      if (scores.isEmpty) {
        return (score: null, setlist: null, missing: 'That setlist is empty');
      }
      final at = setlist.active
          ? (setlist.position - 1).clamp(0, scores.length - 1)
          : 0;
      return (score: scores[at], setlist: setlist, missing: null);
  }
}
