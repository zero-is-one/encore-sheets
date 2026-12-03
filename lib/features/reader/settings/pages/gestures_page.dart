import 'package:flutter_tabler_icons/flutter_tabler_icons.dart';
import 'package:material_ui/material_ui.dart';

import '../../../../core/l10n/l10n.dart';
import '../../reader_models.dart';
import '../settings_rows.dart';
import 'settings_controls.dart';
import 'zone_diagram.dart';

/// Settings › Page turning › Gestures: the page's tap zones as a diagram
/// (tap a zone to choose its action, drag the amber dividers to resize),
/// optional corner shortcuts, the swipe and hold gestures, and what taps
/// with two and three fingers do. Changes
/// apply to the reader straight away ([ReaderPrefs.shared]).
class GesturesPage extends StatefulWidget {
  const GesturesPage({required this.onShowGuide, super.key});

  /// Opens the reader's gesture guide.
  final VoidCallback onShowGuide;

  @override
  State<GesturesPage> createState() => _GesturesPageState();
}

class _GesturesPageState extends State<GesturesPage> {
  final _prefs = ReaderPrefs.shared;
  PageZone _zone = PageZone.left;

  void _set(VoidCallback change) => setState(change);

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final p = _prefs;
    final corner = _zone == PageZone.topLeft || _zone == PageZone.topRight;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        SettingsBlock(
          title: l10n.settingsGroupTapZones,
          child: ZoneDiagram(
            prefs: p,
            selected: _zone,
            onSelect: (z) => _set(() => _zone = z),
            onChanged: () => setState(() {}),
          ),
        ),
        const SizedBox(height: 12),
        if (corner)
          ChoiceChips<CornerAction>(
            options: CornerAction.values,
            selected: _zone == PageZone.topLeft ? p.topLeft : p.topRight,
            label: (a) => a.label(l10n),
            onSelect: (a) => _set(
              () => _zone == PageZone.topLeft ? p.topLeft = a : p.topRight = a,
            ),
          )
        else if (_zone == PageZone.centre)
          SettingsNote(l10n.settingsCentreZoneNote)
        else
          ChoiceChips<ZoneAction>(
            options: ZoneAction.values,
            selected: _zone == PageZone.left ? p.left : p.right,
            label: (a) => a.label(l10n),
            onSelect: (a) =>
                _set(() => _zone == PageZone.left ? p.left = a : p.right = a),
          ),
        SettingsNote(l10n.settingsTapZonesNote),
        SettingsGroup(
          title: l10n.settingsGroupGestures,
          rows: [
            SettingsRow(
              icon: TablerIcons.hand_finger,
              label: l10n.settingsTapZonesTurn,
              toggle: p.tapZones,
              onToggle: () => _set(() => p.tapZones = !p.tapZones),
            ),
            SettingsRow(
              icon: TablerIcons.layout_navbar,
              label: l10n.settingsCornerShortcuts,
              toggle: p.corners,
              onToggle: () => _set(() {
                p.corners = !p.corners;
                if (!p.corners && corner) _zone = PageZone.left;
              }),
            ),
            SettingsRow(
              icon: TablerIcons.hand_move,
              label: l10n.settingsSwipeToTurn,
              toggle: p.swipe,
              onToggle: () => _set(() => p.swipe = !p.swipe),
            ),
            SettingsRow(
              icon: TablerIcons.hand_click,
              label: l10n.settingsHoldForDisplay,
              toggle: p.holdForDisplay,
              onToggle: () => _set(() => p.holdForDisplay = !p.holdForDisplay),
            ),
            SettingsRow(
              icon: TablerIcons.help_circle,
              label: l10n.settingsShowGestureGuide,
              opens: true,
              onTap: widget.onShowGuide,
            ),
          ],
        ),
        if (p.corners) SettingsNote(l10n.settingsCornersNote),
        SettingsBlock(
          title: l10n.settingsGroupTwoFingerTap,
          child: ChoiceChips<FingerTapAction>(
            options: FingerTapAction.values,
            selected: p.twoFingerTap,
            label: (a) => a.label(l10n),
            onSelect: (a) => _set(() => p.twoFingerTap = a),
          ),
        ),
        SettingsBlock(
          title: l10n.settingsGroupThreeFingerTap,
          child: ChoiceChips<FingerTapAction>(
            options: FingerTapAction.values,
            selected: p.threeFingerTap,
            label: (a) => a.label(l10n),
            onSelect: (a) => _set(() => p.threeFingerTap = a),
          ),
        ),
        SettingsNote(l10n.settingsFingerTapsNote),
      ],
    );
  }
}
