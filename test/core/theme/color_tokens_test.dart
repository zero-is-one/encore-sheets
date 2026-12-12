import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

/// Interface colors come from the role tokens in lib/core/theme
/// (EncoreColors.textMuted, .fill, .divider, .scrim …), not from
/// opacities or hex values picked per screen.
void main() {
  final files = Directory('lib')
      .listSync(recursive: true)
      .whereType<File>()
      .where((f) => f.path.endsWith('.dart'))
      .map(
        (f) => (path: f.path.replaceAll(r'\', '/'), text: f.readAsStringSync()),
      )
      .where((f) => !f.path.startsWith('lib/core/theme/'))
      .where((f) => !f.path.startsWith('lib/l10n/'))
      .toList();

  test('UI code uses color role tokens, not white(x)', () {
    // A glow that animates its opacity is the one fair use.
    const allowed = {'lib/core/widgets/press_tap.dart'};
    final offenders = [
      for (final f in files)
        if (!allowed.contains(f.path) && f.text.contains('EncoreColors.white('))
          f.path,
    ];
    expect(
      offenders,
      isEmpty,
      reason: 'Use a role token from EncoreColors (textMuted, fill, divider …)',
    );
  });

  test('no new Color(0x…) literals outside lib/core/theme', () {
    final literal = RegExp(r'Color\(0x[0-9A-Fa-f]+\)');
    final grown = <String>[];
    for (final f in files) {
      final count = literal.allMatches(f.text).length;
      final allowed = _literalsLeft[f.path.substring('lib/'.length)] ?? 0;
      if (count > allowed) grown.add('${f.path}: $count (allowed $allowed)');
    }
    expect(
      grown,
      isEmpty,
      reason:
          'Use a role token (EncoreColors.scrim, .shadow …) or name the '
          'color in lib/core/theme (data colors such as palettes go there)',
    );
  });
}

/// Literal colors not yet moved to the theme: drawing and illustration
/// colors, palettes, and dims at opacities no token has. The count may
/// only go down.
const _literalsLeft = <String, int>{
  'core/widgets/build_badge.dart': 1,
  'core/widgets/color_parts.dart': 10,
  'core/widgets/dashed_box.dart': 1,
  'core/widgets/encore_widgets.dart': 1,
  'core/widgets/score_cover.dart': 2,
  'core/widgets/sidebar_backup_status.dart': 1,
  'features/ensemble/widgets/qr_pattern.dart': 1,
  'features/import/cloud/widgets/cloud_entry_row.dart': 1,
  'features/import/imslp/widgets/imslp_download_view.dart': 1,
  'features/import/other_apps/other_app.dart': 1,
  'features/import/scan/widgets/corner_editor.dart': 1,
  'features/import/scan/widgets/live_view.dart': 1,
  'features/import/scan/widgets/scan_photo.dart': 3,
  'features/library/widgets/spotlight.dart': 3,
  'features/logbook/goals/share_progress_card.dart': 1,
  'features/pages/page_editor_screen.dart': 1,
  'features/pages/widgets/page_thumb.dart': 4,
  'features/pages/widgets/page_tile.dart': 1,
  'features/reader/annotation/ink/ink_lasso.dart': 1,
  'features/reader/annotation/ink/ink_painter.dart': 1,
  'features/reader/annotation/ink/ink_shapes.dart': 2,
  'features/reader/annotation/ink/ink_text_metrics.dart': 1,
  'features/reader/annotation/ink/stamp_loupe.dart': 1,
  'features/reader/annotation/rail/eraser_parts.dart': 2,
  'features/reader/annotation/rail/option_parts.dart': 7,
  'features/reader/annotation/rail/pen_silhouette_painter.dart': 6,
  'features/reader/annotation/rail/text_look.dart': 6,
  'features/reader/annotation/ruler/ruler_layer.dart': 3,
  'features/reader/annotation/stamps/custom_stamps.dart': 1,
  'features/reader/annotation/stamps/stamp_draft.dart': 1,
  'features/reader/annotation/stamps/stamp_kinds.dart': 1,
  'features/reader/annotation/stamps/stamp_maker.dart': 1,
  'features/reader/annotation/stamps/stamp_studio_preview.dart': 1,
  'features/reader/browse/filters/filter_drawer.dart': 1,
  'features/reader/browse/filters/filter_header_controls.dart': 1,
  'features/reader/browse/menu_page_preview.dart': 1,
  'features/reader/browse/row_menu.dart': 1,
  'features/reader/marks/crop_overlay.dart': 1,
  'features/reader/marks/panel_parts.dart': 1,
  'features/reader/marks/score_marks.dart': 13,
  'features/reader/marks/split_line.dart': 4,
  'features/reader/marks/zone_box.dart': 2,
  'features/reader/marks/zone_editor_bar.dart': 1,
  'features/reader/practice/piano/piano_keyboard.dart': 1,
  'features/reader/score_details/details_header.dart': 1,
  'features/reader/score_view/page_shadow.dart': 1,
  'features/reader/seek/seek_track.dart': 1,
  'features/reader/settings/pages/zone_diagram.dart': 3,
  'features/reader/widgets/display_parts.dart': 2,
  'features/reader/widgets/gesture_illustration.dart': 2,
  'features/reader/widgets/pinned_tools_grid.dart': 2,
  'features/reader/widgets/reader_popover_layer.dart': 1,
  'features/reader/widgets/seek_preview.dart': 1,
  'features/sync/ui/device_parts.dart': 1,
  'features/sync/ui/join_view.dart': 2,
  'features/sync/ui/lane_sheet.dart': 2,
  'features/sync/ui/shore_parts.dart': 1,
  'features/sync/ui/status_log.dart': 1,
};
