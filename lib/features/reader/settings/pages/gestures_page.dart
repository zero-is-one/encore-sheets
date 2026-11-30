import 'package:flutter_tabler_icons/flutter_tabler_icons.dart';
import 'package:material_ui/material_ui.dart';

import '../../reader_models.dart';
import '../settings_rows.dart';
import 'settings_controls.dart';
import 'zone_diagram.dart';

/// Settings › Page turning › Gestures: the page's tap zones as a diagram
/// (tap a zone to choose its action, drag the amber dividers to resize),
/// optional corner shortcuts, and the swipe and hold gestures. Changes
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
    final p = _prefs;
    final corner = _zone == PageZone.topLeft || _zone == PageZone.topRight;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        SettingsBlock(
          title: 'TAP ZONES',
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
            label: (a) => a.label,
            onSelect: (a) => _set(
              () => _zone == PageZone.topLeft ? p.topLeft = a : p.topRight = a,
            ),
          )
        else
          ChoiceChips<ZoneAction>(
            options: ZoneAction.values,
            selected: switch (_zone) {
              PageZone.left => p.left,
              PageZone.right => p.right,
              _ => p.centre,
            },
            label: (a) => a.label,
            onSelect: (a) => _set(() {
              switch (_zone) {
                case PageZone.left:
                  p.left = a;
                case PageZone.right:
                  p.right = a;
                default:
                  p.centre = a;
              }
            }),
          ),
        const SettingsNote(
          'Tap a zone to choose what it does. Drag the amber lines to '
          'make a zone wider.',
        ),
        SettingsGroup(
          title: 'GESTURES',
          rows: [
            SettingsRow(
              icon: TablerIcons.hand_finger,
              label: 'Tap zones turn pages',
              toggle: p.tapZones,
              onToggle: () => _set(() => p.tapZones = !p.tapZones),
            ),
            SettingsRow(
              icon: TablerIcons.layout_navbar,
              label: 'Corner shortcuts',
              toggle: p.corners,
              onToggle: () => _set(() {
                p.corners = !p.corners;
                if (!p.corners && corner) _zone = PageZone.left;
              }),
            ),
            SettingsRow(
              icon: TablerIcons.hand_move,
              label: 'Swipe to turn',
              toggle: p.swipe,
              onToggle: () => _set(() => p.swipe = !p.swipe),
            ),
            SettingsRow(
              icon: TablerIcons.hand_click,
              label: 'Hold to annotate',
              toggle: p.holdToAnnotate,
              onToggle: () => _set(() => p.holdToAnnotate = !p.holdToAnnotate),
            ),
            SettingsRow(
              icon: TablerIcons.help_circle,
              label: 'Show gesture guide',
              opens: true,
              onTap: widget.onShowGuide,
            ),
          ],
        ),
        if (p.corners)
          const SettingsNote(
            'Corners only act while the controls are hidden, so the top '
            'bar stays easy to reach.',
          ),
      ],
    );
  }
}
