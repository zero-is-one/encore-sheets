import 'package:flutter_tabler_icons/flutter_tabler_icons.dart';
import 'package:material_ui/material_ui.dart';

import '../../../../core/l10n/l10n.dart';
import '../../../face/face_actions.dart';
import '../../reader_gestures.dart';
import '../../reader_models.dart';
import '../reader_action_groups.dart';
import '../settings_rows.dart';
import 'gesture_action_row.dart';
import 'settings_controls.dart';
import 'zone_diagram.dart';

/// Settings › Page turning › Gestures: the page's tap zones as a diagram
/// (tap a zone to choose its action, drag the amber dividers to resize),
/// optional corner shortcuts, swiping, and what each tap or hold with one
/// or more fingers does, reading and marking up. Changes apply to the reader straight away
/// ([ReaderPrefs.shared]).
class GesturesPage extends StatefulWidget {
  const GesturesPage({super.key});

  @override
  State<GesturesPage> createState() => _GesturesPageState();
}

class _GesturesPageState extends State<GesturesPage> {
  final _prefs = ReaderPrefs.shared;
  PageZone _zone = PageZone.left;

  void _set(VoidCallback change) => setState(change);

  /// [child] when [visible]; otherwise it keeps its room but can't be seen,
  /// tapped or read out.
  Widget _shown(bool visible, Widget child) => Visibility(
    visible: visible,
    maintainSize: true,
    maintainAnimation: true,
    maintainState: true,
    child: child,
  );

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
        // All three choices take the same room, the tallest one's, so
        // tapping another zone doesn't move what's below.
        Stack(
          children: [
            _shown(
              corner,
              ChoiceChips<CornerAction>(
                options: CornerAction.values,
                selected: _zone == PageZone.topRight ? p.topRight : p.topLeft,
                label: (a) => a.label(l10n),
                onSelect: (a) => _set(
                  () => _zone == PageZone.topLeft
                      ? p.topLeft = a
                      : p.topRight = a,
                ),
              ),
            ),
            _shown(
              _zone == PageZone.centre,
              SettingsNote(l10n.settingsCentreZoneNote),
            ),
            _shown(
              !corner && _zone != PageZone.centre,
              ChoiceChips<ZoneAction>(
                options: ZoneAction.values,
                selected: _zone == PageZone.right ? p.right : p.left,
                label: (a) => a.label(l10n),
                onSelect: (a) => _set(
                  () => _zone == PageZone.left ? p.left = a : p.right = a,
                ),
              ),
            ),
          ],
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
          ],
        ),
        if (p.corners) SettingsNote(l10n.settingsCornersNote),
        SettingsGroup(
          title: l10n.settingsGroupTapsHolds,
          rows: [
            for (final g in ReaderGesture.values)
              GestureActionRow(
                icon: g.icon,
                title: g.label(l10n),
                action: p.gestures[g],
                options: offeredReaderActions,
                groupOf: (a) => a.group,
                label: (a) => a.label(l10n),
                onPick: (a) => _set(
                  () => a == null ? p.gestures.remove(g) : p.gestures[g] = a,
                ),
              ),
          ],
        ),
        SettingsNote(l10n.settingsFingerTapsNote),
        SettingsGroup(
          title: l10n.settingsGroupMarkupGestures,
          rows: [
            for (final g in ReaderGesture.whileMarkingUp)
              GestureActionRow(
                icon: g.icon,
                title: g.label(l10n),
                action: p.markupGestures[g],
                options: MarkupAction.values,
                label: (a) => a.label(l10n),
                onPick: (a) => _set(
                  () => a == null
                      ? p.markupGestures.remove(g)
                      : p.markupGestures[g] = a,
                ),
              ),
          ],
        ),
        SettingsNote(l10n.settingsMarkupGesturesNote),
      ],
    );
  }
}
