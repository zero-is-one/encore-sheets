import 'package:font_awesome_flutter/font_awesome_flutter.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/theme/encore_colors.dart';
import '../../../core/theme/encore_theme.dart';
import '../../../core/widgets/encore_widgets.dart';
import '../../../core/widgets/sidebar_parts.dart';

/// Side menu from the toolbar's "…" button, in the sidebar style: tools for
/// this score, ways to add scores and app-wide items, with the sync status
/// and Settings at the bottom. It slides in from the right edge.
class ReaderToolsMenu extends StatelessWidget {
  const ReaderToolsMenu({
    required this.onClose,
    required this.onAnnotate,
    required this.onDisplay,
    required this.onSettings,
    super.key,
  });

  static const width = 280.0;

  final VoidCallback onClose;
  final VoidCallback onAnnotate;
  final VoidCallback onDisplay;
  final VoidCallback onSettings;

  @override
  Widget build(BuildContext context) {
    // Items without an action aren't built yet.
    final sections = <(String, List<(FaIconData, String, VoidCallback?)>)>[
      (
        'EDIT THIS SCORE',
        [
          (FontAwesomeIcons.penNib, 'Annotate', onAnnotate),
          (FontAwesomeIcons.sliders, 'Display', onDisplay),
          (FontAwesomeIcons.link, 'Links', null),
          (FontAwesomeIcons.handPointer, 'Buttons', null),
          (FontAwesomeIcons.layerGroup, 'Rearrange', null),
          (FontAwesomeIcons.cropSimple, 'Crop', null),
          (FontAwesomeIcons.arrowUpFromBracket, 'Share', null),
        ],
      ),
      (
        'ADD SCORES',
        [
          (FontAwesomeIcons.store, 'Store', null),
          (FontAwesomeIcons.cloud, 'Services', null),
          (FontAwesomeIcons.camera, 'Scan', null),
          (FontAwesomeIcons.fileLines, 'Templates', null),
        ],
      ),
      (
        'MORE',
        [
          (FontAwesomeIcons.keyboard, 'Piano', null),
          (FontAwesomeIcons.microphone, 'Record', null),
          (FontAwesomeIcons.circlePlay, 'Cue', null),
          (FontAwesomeIcons.gaugeHigh, 'Dashboard', null),
          (FontAwesomeIcons.arrowsRotate, 'Sync', null),
          (FontAwesomeIcons.clockRotateLeft, 'Backup', null),
          (FontAwesomeIcons.circleQuestion, 'Support', null),
        ],
      ),
    ];
    return TweenAnimationBuilder<double>(
      tween: Tween(begin: 1, end: 0),
      duration: const Duration(milliseconds: 220),
      curve: Curves.easeOutCubic,
      builder: (_, t, child) =>
          FractionalTranslation(translation: Offset(t, 0), child: child),
      child: Container(
        width: width,
        decoration: BoxDecoration(
          color: EncoreColors.ink,
          border: Border(left: BorderSide(color: EncoreColors.white(0.1))),
          boxShadow: const [
            BoxShadow(color: Color(0x66000000), blurRadius: 40),
          ],
        ),
        child: SafeArea(
          left: false,
          child: Column(
            children: [
              _header(),
              Expanded(
                child: ListView(
                  padding: const EdgeInsets.fromLTRB(12, 16, 12, 16),
                  children: [
                    for (final (i, (label, items)) in sections.indexed) ...[
                      if (i > 0) const SizedBox(height: 24),
                      SidebarSectionLabel(label),
                      for (final (icon, text, onTap) in items)
                        SidebarNavItem(
                          icon: icon,
                          label: text,
                          count: '',
                          onTap: onTap ?? () {},
                        ),
                    ],
                  ],
                ),
              ),
              // Sync and storage status, then Settings, pinned at the bottom.
              SidebarFooter(onSettings: onSettings),
            ],
          ),
        ),
      ),
    );
  }

  /// "Tools" title and close button, 72 high like the sidebar's brand row.
  Widget _header() => Container(
    height: 72,
    padding: const EdgeInsets.only(left: 24, right: 12),
    decoration: BoxDecoration(
      border: Border(bottom: BorderSide(color: EncoreColors.white(0.06))),
    ),
    child: Row(
      children: [
        Expanded(child: Text('Tools', style: EncoreText.serif(size: 22))),
        SizedBox.square(
          dimension: 40,
          child: Tap(
            onTap: onClose,
            radius: 8,
            child: Center(
              child: Fa(
                FontAwesomeIcons.xmark,
                size: 16,
                color: EncoreColors.white(0.7),
              ),
            ),
          ),
        ),
      ],
    ),
  );
}
