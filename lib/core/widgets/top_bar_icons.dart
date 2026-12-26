import 'package:material_ui/material_ui.dart';

/// The reader top bar's icons: Tabler's outlines (MIT) with each stroke
/// tuned so all of them look equally thick at the bar's size, where
/// Tabler's crowded icons (the brush, the tools) look heavier than its open
/// ones (the search glass).
///
/// Built from the SVGs in `tool/top_bar_icons/` by `build_font.py` there;
/// code points follow its list.
abstract final class TopBarIcons {
  static const _family = 'TopBarIcons';

  static const scores = IconData(0xe000, fontFamily: _family);
  static const setlists = IconData(0xe001, fontFamily: _family);
  static const search = IconData(0xe002, fontFamily: _family);
  static const import = IconData(0xe003, fontFamily: _family);
  static const annotate = IconData(0xe004, fontFamily: _family);
  static const bookmarks = IconData(0xe005, fontFamily: _family);
  static const more = IconData(0xe006, fontFamily: _family);

  // The Practice button, one per tool.
  static const metronome = IconData(0xe007, fontFamily: _family);
  static const tuner = IconData(0xe008, fontFamily: _family);
  static const tone = IconData(0xe009, fontFamily: _family);
  static const audio = IconData(0xe00a, fontFamily: _family);
  static const notes = IconData(0xe00b, fontFamily: _family);
}
