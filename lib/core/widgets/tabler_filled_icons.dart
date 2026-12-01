import 'package:material_ui/material_ui.dart';

/// Filled Tabler icons that `flutter_tabler_icons` doesn't have yet (it ships
/// Tabler v3.19). Drawn from Tabler's own filled webfont, v3.55.0, bundled at
/// `assets/fonts/tabler/` (MIT). Code points come from that release's
/// `tabler-icons-filled.css`. Draw them with `AppIcon` like any other icon.
///
/// Prefer `TablerIcons.<name>_filled` when the package has it.
abstract final class TablerFilledIcons {
  static const _family = 'TablerIconsFilled';

  static const IconData fileMusic = IconData(0x10199, fontFamily: _family);
  static const IconData playlist = IconData(0x101b7, fontFamily: _family);
}
