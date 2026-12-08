import 'dart:ui';

/// What an Ensemble session sends, one JSON object per line, each with a
/// type `t`:
///
/// Leader to followers:
/// - `welcome` the leader's name, answering `hello`.
/// - `state` the score (title, uid) and 0-based page now leading.
/// - `cmd` a remote control command ([RemoteCommand], and `page`).
/// - `watch` start (`on`) or stop sending screen frames.
/// - `libq` asks for the follower's library ([LibraryEntry] list).
/// - `copy` a score package (`.encorescore`, base64) the follower asked for.
/// - `mirror` the page a spread follower shows, drawn with its ink (PNG,
///   base64), and its links and buttons ([MirrorMark]).
///
/// Followers to the leader:
/// - `hello` the device's name.
/// - `status` where it is and how it's held ([PeerStatus]).
/// - `lib` its library, answering `libq`.
/// - `need` it has no copy of the leader's score (uid, title).
/// - `frame` its screen (PNG, base64) while watched.
/// - `turn` a spread follower turned (`dir`).
/// - `tap` a spread follower tapped its mirrored page at (`x`, `y`), in
///   page fractions.
abstract final class EnsembleMsg {
  static const welcome = 'welcome';
  static const state = 'state';
  static const command = 'cmd';
  static const watch = 'watch';
  static const libraryQuery = 'libq';
  static const copy = 'copy';
  static const mirror = 'mirror';
  static const hello = 'hello';
  static const status = 'status';
  static const library = 'lib';
  static const need = 'need';
  static const frame = 'frame';
  static const turn = 'turn';
  static const tap = 'tap';
}

/// What the leader shares: the score it's on (title and library uid) and
/// the 0-based page.
typedef EnsembleState = ({String title, String uid, int page});

Map<String, Object?> stateToJson(EnsembleState s) => {
  't': EnsembleMsg.state,
  'title': s.title,
  'uid': s.uid,
  'page': s.page,
};

EnsembleState stateFromJson(Map<Object?, Object?> m) => (
  title: m['title'] as String? ?? '',
  uid: m['uid'] as String? ?? '',
  page: (m['page'] as num?)?.toInt() ?? 0,
);

/// The remote control's buttons. Up and down depend on the device: held
/// upright with half-page turns on, they turn half a page; otherwise they
/// move to the top or bottom of the page.
enum RemoteCommand { next, previous, up, down, page }

/// A follower as the leader knows it: its name, where it is, and how it's
/// held.
class PeerStatus {
  const PeerStatus({
    required this.name,
    this.portrait = false,
    this.title = '',
    this.uid = '',
    this.page = 0,
    this.pages = 0,
    this.halfTurns = false,
    this.spread = false,
    this.right = true,
  });

  factory PeerStatus.fromJson(String name, Map<Object?, Object?> m) =>
      PeerStatus(
        name: name,
        portrait: m['portrait'] == true,
        title: m['title'] as String? ?? '',
        uid: m['uid'] as String? ?? '',
        page: (m['page'] as num?)?.toInt() ?? 0,
        pages: (m['pages'] as num?)?.toInt() ?? 0,
        halfTurns: m['half'] == true,
        spread: m['spread'] == true,
        right: m['right'] != false,
      );

  final String name;

  /// Held upright (taller than wide).
  final bool portrait;

  /// The score showing (empty: none) and its 0-based page of [pages].
  final String title;
  final String uid;
  final int page;
  final int pages;

  /// Half-page turns are on for the score showing.
  final bool halfTurns;

  /// Showing the other half of the leader's spread ([MirrorFrame]).
  final bool spread;

  /// In a spread: shows the right-hand page (else the left).
  final bool right;

  Map<String, Object?> toJson() => {
    't': EnsembleMsg.status,
    'portrait': portrait,
    'title': title,
    'uid': uid,
    'page': page,
    'pages': pages,
    'half': halfTurns,
    'spread': spread,
    'right': right,
  };
}

/// One score in a follower's library, as the remote lists it.
class LibraryEntry {
  const LibraryEntry({
    required this.uid,
    required this.title,
    this.composer = '',
    this.genre = '',
    this.tags = const [],
    this.labels = const [],
  });

  factory LibraryEntry.fromJson(Map<Object?, Object?> m) => LibraryEntry(
    uid: m['uid'] as String? ?? '',
    title: m['title'] as String? ?? '',
    composer: m['composer'] as String? ?? '',
    genre: m['genre'] as String? ?? '',
    tags: [...?(m['tags'] as List?)?.whereType<String>()],
    labels: [...?(m['labels'] as List?)?.whereType<String>()],
  );

  final String uid;
  final String title;
  final String composer;
  final String genre;
  final List<String> tags;
  final List<String> labels;

  Map<String, Object?> toJson() => {
    'uid': uid,
    'title': title,
    if (composer.isNotEmpty) 'composer': composer,
    if (genre.isNotEmpty) 'genre': genre,
    if (tags.isNotEmpty) 'tags': tags,
    if (labels.isNotEmpty) 'labels': labels,
  };

  /// Matches [query] in its title, composer, genre, tags or labels.
  bool matches(String query) {
    final q = query.trim().toLowerCase();
    if (q.isEmpty) return true;
    return [
      title,
      composer,
      genre,
      ...tags,
      ...labels,
    ].any((s) => s.toLowerCase().contains(q));
  }
}

/// The same score on two devices: the same library uid (synced or shared
/// copies keep it), or else the same title.
bool sameScore(String uidA, String titleA, String uidB, String titleB) {
  if (uidA.isNotEmpty && uidA == uidB) return true;
  return titleA.trim().toLowerCase() == titleB.trim().toLowerCase();
}

/// The scores every library in [libraries] has, as the first one lists
/// them, sorted by title. Empty with no libraries.
List<LibraryEntry> sharedEntries(List<List<LibraryEntry>> libraries) {
  if (libraries.isEmpty) return const [];
  final out = [
    for (final e in libraries.first)
      if (libraries
          .skip(1)
          .every(
            (lib) => lib.any((o) => sameScore(e.uid, e.title, o.uid, o.title)),
          ))
        e,
  ];
  out.sort((a, b) => a.title.toLowerCase().compareTo(b.title.toLowerCase()));
  return out;
}

/// How the remote's library can be browsed.
enum LibraryFacet { title, composer, genre, tag, label }

/// [e]'s values for [f] (a score can have several tags or labels).
List<String> facetValues(LibraryEntry e, LibraryFacet f) => switch (f) {
  LibraryFacet.title => [e.title],
  LibraryFacet.composer => [if (e.composer.isNotEmpty) e.composer],
  LibraryFacet.genre => [if (e.genre.isNotEmpty) e.genre],
  LibraryFacet.tag => e.tags,
  LibraryFacet.label => e.labels,
};

/// [entries] grouped by their values for [f], groups sorted by name.
Map<String, List<LibraryEntry>> groupByFacet(
  List<LibraryEntry> entries,
  LibraryFacet f,
) {
  final groups = <String, List<LibraryEntry>>{};
  for (final e in entries) {
    for (final v in facetValues(e, f)) {
      (groups[v] ??= []).add(e);
    }
  }
  final keys = groups.keys.toList()
    ..sort((a, b) => a.toLowerCase().compareTo(b.toLowerCase()));
  return {for (final k in keys) k: groups[k]!};
}

/// The page a spread follower shows while the leader shows [leaderPage]:
/// the one after it on the right, the one before it on the left. Null
/// when there's no such page in a score [pages] long.
int? spreadPage(int leaderPage, {required bool right, required int pages}) {
  final p = right ? leaderPage + 1 : leaderPage - 1;
  return p < 0 || p >= pages ? null : p;
}

/// A link or button on a mirrored page, for the follower to draw and tap.
class MirrorMark {
  const MirrorMark({
    required this.at,
    required this.label,
    required this.color,
    required this.button,
  });

  factory MirrorMark.fromJson(Map<Object?, Object?> m) => MirrorMark(
    at: Offset(
      (m['x'] as num?)?.toDouble() ?? 0,
      (m['y'] as num?)?.toDouble() ?? 0,
    ),
    label: m['label'] as String? ?? '',
    color: Color((m['color'] as num?)?.toInt() ?? 0xFFFFB020),
    button: m['button'] == true,
  );

  /// Where it sits, in page fractions.
  final Offset at;
  final String label;
  final Color color;

  /// A button (drawn as a pill) rather than a link (a circle).
  final bool button;

  Map<String, Object?> toJson() => {
    'x': at.dx,
    'y': at.dy,
    'label': label,
    'color': color.toARGB32(),
    'button': button,
  };
}

/// How near a tap must land to a mark's centre, in page widths.
const mirrorTapReach = 0.05;

/// The index in [marks] nearest the tap at [tap] (page fractions on a page
/// [aspect] wide over tall), if within [mirrorTapReach].
int? hitMark(List<Offset> marks, Offset tap, double aspect) {
  int? best;
  var bestDistance = mirrorTapReach;
  for (final (i, m) in marks.indexed) {
    // Distances in page widths: a page fraction down is 1/aspect widths.
    final dx = m.dx - tap.dx;
    final dy = (m.dy - tap.dy) / aspect;
    final d = Offset(dx, dy).distance;
    if (d <= bestDistance) {
      best = i;
      bestDistance = d;
    }
  }
  return best;
}
