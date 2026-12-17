import 'package:material_ui/material_ui.dart';

/// Outline Tabler icons that `flutter_tabler_icons` doesn't have yet. Cut
/// from Tabler's own webfont, v3.59.0 (MIT), down to the glyphs listed here:
///
///     pyftsubset tabler-icons.ttf --unicodes=U+1018A --notdef-outline \
///       --output-file=assets/fonts/tabler/tabler-icons-extra.ttf
///
/// Code points come from that release's `tabler-icons.css`. Prefer
/// `TablerIcons.<name>` when the package has it.
abstract final class TablerExtraIcons {
  static const _family = 'TablerIconsExtra';

  static const IconData brandDropbox = IconData(0x1018a, fontFamily: _family);
}
