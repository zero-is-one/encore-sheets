import 'package:flutter_tabler_icons/flutter_tabler_icons.dart';
import 'package:material_ui/material_ui.dart';

import '../app_prefs.dart';
import '../settings_rows.dart';
import 'settings_controls.dart';

/// Settings › Annotation › Stylus: pressure and tilt, starting markup when
/// the stylus touches the page and returning to reading when it lifts,
/// the side button, and whether a finger draws.
class StylusPage extends StatelessWidget {
  const StylusPage({super.key});

  static const _buttons = ['Eraser', 'Highlighter', 'Undo', 'Off'];
  static const _delays = [1, 3, 5];

  @override
  Widget build(BuildContext context) {
    final s = StylusPrefs.shared;
    return ListenableBuilder(
      listenable: s,
      builder: (context, _) => Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          SettingsGroup(
            title: 'PEN',
            rows: [
              SettingsRow(
                icon: TablerIcons.signature,
                label: 'Pressure changes width',
                toggle: s.pressure,
                onToggle: () => s.update(() => s.pressure = !s.pressure),
              ),
              SettingsRow(
                icon: TablerIcons.angle,
                label: 'Tilt shades like a pencil',
                toggle: s.tilt,
                onToggle: () => s.update(() => s.tilt = !s.tilt),
              ),
              SettingsRow(
                icon: TablerIcons.click,
                label: 'Side button',
                value: s.button,
                onCycle: () => s.update(
                  () => s.button =
                      _buttons[(_buttons.indexOf(s.button) + 1) %
                          _buttons.length],
                ),
              ),
            ],
          ),
          SettingsGroup(
            title: 'MARKUP MODE',
            rows: [
              SettingsRow(
                icon: TablerIcons.ballpen,
                label: 'Start markup when the stylus touches',
                toggle: s.startOnTouch,
                onToggle: () =>
                    s.update(() => s.startOnTouch = !s.startOnTouch),
              ),
              SettingsRow(
                icon: TablerIcons.book_2,
                label: 'Return to reading when it lifts',
                toggle: s.returnOnLift,
                onToggle: () =>
                    s.update(() => s.returnOnLift = !s.returnOnLift),
              ),
              if (s.returnOnLift)
                SettingsRow(
                  icon: TablerIcons.clock,
                  label: 'After',
                  value: '${s.returnDelay} s',
                  onCycle: () => s.update(
                    () => s.returnDelay =
                        _delays[(_delays.indexOf(s.returnDelay) + 1) %
                            _delays.length],
                  ),
                ),
              SettingsRow(
                icon: TablerIcons.hand_finger,
                label: 'Finger draws too',
                toggle: s.fingerDraws,
                onToggle: () => s.update(() => s.fingerDraws = !s.fingerDraws),
              ),
            ],
          ),
          const SettingsNote(
            'With tilt on, lay the stylus over to shade with the pen: the '
            'line gets wider and lighter. Not every stylus reports tilt. '
            'With "Finger draws" off, fingers scroll and turn pages while '
            'you mark up with the stylus.',
          ),
        ],
      ),
    );
  }
}
