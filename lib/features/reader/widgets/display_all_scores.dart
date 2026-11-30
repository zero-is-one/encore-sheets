import 'package:flutter_tabler_icons/flutter_tabler_icons.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/theme/encore_colors.dart';
import '../../../core/theme/encore_theme.dart';
import '../../../core/widgets/encore_widgets.dart';
import '../reader_models.dart';
import 'display_parts.dart';

/// The Display card's "All scores" section: the reader preferences shared
/// by every score (turn gestures and controls), collapsed until tapped,
/// with a link to the full Reader settings.
class DisplayAllScores extends StatefulWidget {
  const DisplayAllScores({
    required this.prefs,
    required this.onChanged,
    required this.onSettings,
    super.key,
  });

  final ReaderPrefs prefs;
  final VoidCallback onChanged;

  /// Opens the full Reader settings card.
  final VoidCallback onSettings;

  @override
  State<DisplayAllScores> createState() => _DisplayAllScoresState();
}

class _DisplayAllScoresState extends State<DisplayAllScores> {
  bool _open = false;

  void _flip(VoidCallback change) {
    change();
    widget.onChanged();
    setState(() {});
  }

  @override
  Widget build(BuildContext context) {
    final p = widget.prefs;
    final muted = EncoreColors.white(0.5);
    return DisplaySection(
      label: 'ALL SCORES',
      onHeaderTap: () => setState(() => _open = !_open),
      trailing: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (!_open)
            Text(
              'Turns and controls',
              style: EncoreText.sans(size: 12, color: muted),
            ),
          const SizedBox(width: 6),
          AppIcon(
            _open ? TablerIcons.chevron_up : TablerIcons.chevron_down,
            size: 14,
            color: muted,
          ),
        ],
      ),
      children: [
        if (_open) ...[
          DisplaySwitchRow(
            title: 'Tap edges to turn',
            value: p.tapZones,
            onTap: () => _flip(() => p.tapZones = !p.tapZones),
          ),
          DisplaySwitchRow(
            title: 'Swipe to turn',
            value: p.swipe,
            onTap: () => _flip(() => p.swipe = !p.swipe),
          ),
          DisplaySwitchRow(
            title: 'Show page number on turn',
            value: p.pagePill,
            onTap: () => _flip(() => p.pagePill = !p.pagePill),
          ),
          DisplaySwitchRow(
            title: 'Always show seek bar',
            value: p.alwaysShowSeek,
            onTap: () => _flip(() => p.alwaysShowSeek = !p.alwaysShowSeek),
          ),
          Tap(
            onTap: widget.onSettings,
            radius: 10,
            child: SizedBox(
              height: 44,
              child: Row(
                children: [
                  AppIcon(TablerIcons.settings, size: 14, color: muted),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      'All reader settings',
                      style: EncoreText.sans(size: 14),
                    ),
                  ),
                  AppIcon(TablerIcons.chevron_right, size: 14, color: muted),
                ],
              ),
            ),
          ),
        ],
      ],
    );
  }
}
