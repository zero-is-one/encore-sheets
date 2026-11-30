import 'package:material_ui/material_ui.dart';

import '../../../core/sample_data/sample_library.dart';
import '../../../core/theme/encore_colors.dart';

/// A bookmark: a page, or a range of pages ([end]) that can play as its
/// own item in a setlist ([ownItem]). Pages are 0-based.
class Bookmark {
  Bookmark({
    required this.title,
    required this.start,
    required this.color,
    this.end,
    this.ownItem = false,
  });

  String title;
  int start;
  int? end;
  Color color;
  bool ownItem;

  String get pages => end == null || end == start
      ? 'p. ${start + 1}'
      : 'pp. ${start + 1}–${end! + 1}';
}

/// A repeat or coda jump: tapping its marker on page [from] at [at] (page
/// fractions) jumps to page [to], landing at [landing].
class JumpLink {
  JumpLink({
    required this.label,
    required this.from,
    required this.at,
    required this.to,
    this.landing = const Offset(0.08, 0.1),
  });

  String label;
  int from;
  Offset at;
  int to;
  Offset landing;
}

/// What an on-page button does when tapped while reading.
enum ButtonAction {
  nextPiece('Next setlist piece'),
  previousPiece('Previous setlist piece'),
  metronome('Start / stop metronome'),
  tempo('Set metronome tempo'),
  pitch('Play a pitch'),
  audio('Play / pause audio'),
  page('Go to page'),
  website('Open a website');

  const ButtonAction(this.label);
  final String label;
}

/// A tappable button placed on a page.
class PageButton {
  PageButton({
    required this.page,
    required this.at,
    required this.label,
    required this.action,
    this.color = EncoreColors.sky,
    this.value = '',
  });

  int page;
  Offset at;
  String label;
  ButtonAction action;
  Color color;

  /// The action's setting: a tempo, a pitch, a page number or a web address.
  String value;
}

/// A region of printed music ([rect] on page [from], in page fractions)
/// pasted on [page] with its top-left at [at].
class PastedMusic {
  PastedMusic({
    required this.from,
    required this.rect,
    required this.page,
    required this.at,
  });

  final int from;
  final Rect rect;
  int page;
  Offset at;
}

/// Colours offered for bookmarks and buttons.
const markColors = [
  EncoreColors.amber,
  EncoreColors.sky,
  EncoreColors.emerald,
  EncoreColors.rose,
  Color(0xFFA78BFA),
];

/// Bookmarks, jump links, on-page buttons and half-page splits of one
/// score, kept in memory for this run of the app ([of]).
class ScoreMarks extends ChangeNotifier {
  ScoreMarks._();

  factory ScoreMarks._sample() => ScoreMarks._()
    ..bookmarks.addAll([
      for (final (i, t) in sampleBookmarks.indexed)
        Bookmark(title: t, start: i, color: markColors[i % 4]),
    ])
    ..links.add(
      JumpLink(
        label: 'D.C. al Fine',
        from: 3,
        at: const Offset(0.78, 0.9),
        to: 0,
      ),
    )
    ..buttons.add(
      PageButton(
        page: 0,
        at: const Offset(0.82, 0.045),
        label: '♩ = 108',
        action: ButtonAction.tempo,
        value: '108',
      ),
    );

  static final _all = <int, ScoreMarks>{};

  /// The marks of score [id], starting from the sample marks.
  static ScoreMarks of(int id) => _all.putIfAbsent(id, ScoreMarks._sample);

  final List<Bookmark> bookmarks = [];
  final List<JumpLink> links = [];
  final List<PageButton> buttons = [];

  /// Printed music copied from one page and pasted on another, and boxes
  /// cut out of the printed music (painted over in the paper colour).
  final List<PastedMusic> pastes = [];
  final List<({int page, Rect rect})> cuts = [];

  /// Reflow: the systems found on each page (page fractions, top to
  /// bottom). Sample zones stand in for detection until the PDF package
  /// is chosen; [zonesOf] fills them in on first use.
  final Map<int, List<Rect>> zones = {};

  List<Rect> zonesOf(int page) => zones.putIfAbsent(
    page,
    () => [
      for (var i = 0; i < 5; i++)
        Rect.fromLTWH(0.05, 0.13 + i * 0.165, 0.9, 0.15),
    ],
  );

  /// Half-page split of each page, as a fraction of its height.
  final Map<int, double> splits = {};

  static const defaultSplit = 0.5;
  double splitOf(int page) => splits[page] ?? defaultSplit;

  /// Call after changing any mark.
  void changed() => notifyListeners();
}
