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
    if (parts.length == 1 && parts[0].toLowerCase() == 'setlists') {
      return const SetlistsLink();
    }
    if (parts.length != 2) return null;
    final id = parts[1];
    return switch (parts[0].toLowerCase()) {
      'score' => ScoreLink(id),
      'setlist' => SetlistLink(
        id,
        piece: uri.queryParameters['piece'],
        slot: int.tryParse(uri.queryParameters['slot'] ?? ''),
      ),
      _ => null,
    };
  }
}

final class ScoreLink extends EncoreLink {
  const ScoreLink(this.id);

  /// The score's uid, or (older links) its library id.
  final String id;

  /// `encore://score/<id>`.
  Uri get uri => Uri(scheme: 'encore', host: 'score', pathSegments: [id]);

  @override
  bool operator ==(Object other) => other is ScoreLink && other.id == id;

  @override
  int get hashCode => id.hashCode;
}

final class SetlistLink extends EncoreLink {
  const SetlistLink(this.id, {this.piece, this.slot});
  final String id;

  /// The piece to open it at: the score's uid, and its 0-based place among
  /// the setlist's scores when the link was made. The place tells apart two
  /// of the same score, and stands in for a piece that's gone.
  final String? piece;
  final int? slot;

  /// `encore://setlist/<id>?piece=<uid>&slot=<n>`.
  Uri get uri => Uri(
    scheme: 'encore',
    host: 'setlist',
    pathSegments: [id],
    queryParameters: piece == null && slot == null
        ? null
        : {'piece': ?piece, if (slot != null) 'slot': '$slot'},
  );

  @override
  bool operator ==(Object other) =>
      other is SetlistLink &&
      other.id == id &&
      other.piece == piece &&
      other.slot == slot;

  @override
  int get hashCode => Object.hash(id, piece, slot);
}

/// `encore://setlists`: the Setlists list.
final class SetlistsLink extends EncoreLink {
  const SetlistsLink();

  static final uri = Uri(scheme: 'encore', host: 'setlists');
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
/// at its [slot] there; or, when the library hasn't got it, [missing] says
/// why.
typedef LinkTarget = ({
  Score? score,
  Setlist? setlist,
  int? slot,
  LinkMissing? missing,
});

/// Looks [link] up in [library]. A score in the Trash counts as missing; a
/// setlist opens at the piece the link names, or else at its current piece
/// when it's playing, else its first. ([SetlistsLink] leads to no score.)
LinkTarget resolveLink(EncoreLink link, Library library) {
  LinkTarget missing(LinkMissing why) =>
      (score: null, setlist: null, slot: null, missing: why);
  switch (link) {
    case SetlistsLink():
      return (score: null, setlist: null, slot: null, missing: null);
    case ScoreLink(:final id):
      final local = int.tryParse(id);
      final score =
          library.scores.where((s) => s.uid == id).firstOrNull ??
          library.scores.where((s) => s.id == local).firstOrNull;
      return score == null
          ? missing(LinkMissing.score)
          : (score: score, setlist: null, slot: null, missing: null);
    case SetlistLink(:final id, :final piece, :final slot):
      final setlist =
          library.setlists.where((l) => l.uid == id).firstOrNull ??
          library.setlistById(id);
      if (setlist == null) return missing(LinkMissing.setlist);
      final entry = piece == null && slot == null
          ? setlist.resumeEntry
          : _entryAt(setlist, piece, slot ?? 0);
      if (entry == null) return missing(LinkMissing.emptySetlist);
      return (
        score: entry.score,
        setlist: setlist,
        slot: entry.slot,
        missing: null,
      );
  }
}

/// [setlist]'s entry for the score with uid [piece] nearest [slot] (the
/// setlist may have been changed since the link was made); without one,
/// what's at [slot] now, or after it.
({int slot, Score score})? _entryAt(Setlist setlist, String? piece, int slot) {
  final entries = setlist.availableEntries;
  ({int slot, Score score})? nearest;
  for (final e in entries) {
    if (e.score.uid != piece) continue;
    if (nearest == null ||
        (e.slot - slot).abs() < (nearest.slot - slot).abs()) {
      nearest = e;
    }
  }
  return nearest ??
      entries.where((e) => e.slot >= slot).firstOrNull ??
      entries.lastOrNull;
}
