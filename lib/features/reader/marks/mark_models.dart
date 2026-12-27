import 'package:material_ui/material_ui.dart';

import '../../../core/midi/midi_message.dart';
import '../../../core/theme/encore_colors.dart';
import 'button_action.dart';

/// A repeat or coda jump: tapping its start marker on page [from] at [at]
/// (page fractions) jumps to page [to], with [landing] near the top of
/// the screen. Drawn as a numbered circle in [color] at both ends; [size]
/// is its radius on screen (null: the app's default, [LinkLook.size]).
/// The score's list order is the order "next link" follows.
class JumpLink {
  JumpLink({
    required this.label,
    required this.from,
    required this.at,
    required this.to,
    this.landing = const Offset(0.08, 0.1),
    this.color = EncoreColors.amber,
    this.size,
  });

  String label;
  int from;
  Offset at;
  int to;
  Offset landing;
  Color color;
  double? size;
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
    this.size = ButtonSize.medium,
    this.wait = 0,
    this.waitUnit = WaitUnit.seconds,
    this.dottedBeat = false,
    List<MidiMessage>? midi,
  }) : midi = midi ?? [];

  int page;
  Offset at;
  String label;
  ButtonAction action;
  Color color;
  ButtonSize size;

  /// The action's setting (see [ButtonAction.value]): a tempo, a pitch,
  /// a written note, a page number, a web address, a file path, a start
  /// time or a score.
  String value;

  /// How long it waits after a tap before it acts, in [waitUnit]s (0: it
  /// acts at once). Kept, but not used, while its action can't wait.
  int wait;
  WaitUnit waitUnit;

  /// A tempo ([ButtonAction.tempo]) counts dotted quarters, not eighths,
  /// where the time signature has the choice.
  bool dottedBeat;

  bool get waits => wait > 0 && action.canWait;

  /// The messages [ButtonAction.midi] sends, in order.
  final List<MidiMessage> midi;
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

  /// Whether [o] is this paste, perhaps read again from storage.
  bool sameAs(PastedMusic o) =>
      from == o.from &&
      page == o.page &&
      (at - o.at).distance < 1e-6 &&
      sameBox(rect, o.rect);
}

/// Whether [a] and [b] are one box: saved and read again, its far edges can
/// come back a rounding off.
bool sameBox(Rect a, Rect b) =>
    (a.topLeft - b.topLeft).distance < 1e-6 &&
    (a.bottomRight - b.bottomRight).distance < 1e-6;

/// Link colours, taken in turn as links are added ([nextLinkColor]).
const linkColors = [
  Color(0xFFF5B841),
  Color(0xFF38BDF8),
  Color(0xFF34D399),
  Color(0xFFFB7185),
  Color(0xFFA78BFA),
  Color(0xFFF97316),
  Color(0xFF22D3EE),
  Color(0xFFA3E635),
  Color(0xFFF472B6),
  Color(0xFF818CF8),
  Color(0xFFFACC15),
  Color(0xFF2DD4BF),
];

/// The colour for a score's next link, after the [count] it has.
Color nextLinkColor(int count) => linkColors[count % linkColors.length];

/// Colors offered for bookmarks and buttons,
/// taken in turn as bookmarks are added. Amber comes last, so a new one
/// doesn't look chosen.
const markColors = [
  EncoreColors.sky,
  EncoreColors.emerald,
  EncoreColors.rose,
  Color(0xFFA78BFA),
  EncoreColors.amber,
];
