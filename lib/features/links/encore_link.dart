import '../../core/l10n/l10n.dart';
import '../../core/sample_data/sample_library.dart';

/// An `encore://` link the app opens, as `scoreLink` and `setlistLink` make
/// (`encore://score/<id>`, `encore://setlist/<id>`, see share_formats.dart).
///
/// The id is the permanent uid synced devices share, so a link copied on
/// one device opens on another. Older links carry this device's library
/// id, which still works here.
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
      'score' => ScoreLink(id),
      'setlist' => SetlistLink(id),
      _ => null,
    };
  }
}

final class ScoreLink extends EncoreLink {
  const ScoreLink(this.id);

  /// The score's uid, or (older links) its library id.
  final String id;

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

/// Why a link can't be opened here.
enum LinkMissing {
  score,
  setlist,
  emptySetlist;

  /// What to tell the reader.
  String message(AppLocalizations l10n) => switch (this) {
    score => l10n.linksScoreMissing,
    setlist => l10n.linksSetlistMissing,
    emptySetlist => l10n.linksSetlistEmpty,
  };
}

/// Where a link leads: a score to read, from a setlist when one is given;
/// or, when the library hasn't got it, [missing] says why.
typedef LinkTarget = ({Score? score, Setlist? setlist, LinkMissing? missing});

/// Looks [link] up in [library]. A score in the Trash counts as missing; a
/// setlist opens at its current piece when it's playing, else its first.
LinkTarget resolveLink(EncoreLink link, Library library) {
  switch (link) {
    case ScoreLink(:final id):
      final local = int.tryParse(id);
      final score =
          library.scores.where((s) => s.uid == id).firstOrNull ??
          library.scores.where((s) => s.id == local).firstOrNull;
      return score == null
          ? (score: null, setlist: null, missing: LinkMissing.score)
          : (score: score, setlist: null, missing: null);
    case SetlistLink(:final id):
      final setlist =
          library.setlists.where((l) => l.uid == id).firstOrNull ??
          library.setlistById(id);
      final scores = setlist?.scores ?? const <Score>[];
      if (setlist == null) {
        return (score: null, setlist: null, missing: LinkMissing.setlist);
      }
      if (scores.isEmpty) {
        return (score: null, setlist: null, missing: LinkMissing.emptySetlist);
      }
      final at = setlist.active
          ? (setlist.position - 1).clamp(0, scores.length - 1)
          : 0;
      return (score: scores[at], setlist: setlist, missing: null);
  }
}
