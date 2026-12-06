import 'package:flutter_tabler_icons/flutter_tabler_icons.dart';
import 'package:material_ui/material_ui.dart';

import '../../../../core/l10n/l10n.dart';
import '../app_prefs.dart';
import '../settings_rows.dart';
import 'settings_controls.dart';

/// Settings › Annotation › Stylus: pressure and tilt, starting markup when
/// the stylus touches the page and returning to reading when it lifts,
/// the side button, and whether a finger draws.
class StylusPage extends StatelessWidget {
  const StylusPage({super.key});

  static const _buttons = StylusPrefs.buttons;
  static const _delays = [1, 3, 5];

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final s = StylusPrefs.shared;
    return ListenableBuilder(
      listenable: s,
      builder: (context, _) => Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          SettingsGroup(
            title: l10n.settingsGroupPen,
            rows: [
              SettingsRow(
                icon: TablerIcons.signature,
                label: l10n.settingsStylusPressure,
                toggle: s.pressure,
                onToggle: () => s.update(() => s.pressure = !s.pressure),
              ),
              SettingsRow(
                icon: TablerIcons.angle,
                label: l10n.settingsStylusTilt,
                toggle: s.tilt,
                onToggle: () => s.update(() => s.tilt = !s.tilt),
              ),
              SettingsRow(
                icon: TablerIcons.click,
                label: l10n.settingsStylusSideButton,
                value: StylusPrefs.buttonLabel(l10n, s.button),
                onCycle: () => s.update(
                  () => s.button =
                      _buttons[(_buttons.indexOf(s.button) + 1) %
                          _buttons.length],
                ),
              ),
            ],
          ),
          SettingsGroup(
            title: l10n.settingsGroupMarkupMode,
            rows: [
              SettingsRow(
                icon: TablerIcons.ballpen,
                label: l10n.settingsStylusStartOnTouch,
                toggle: s.startOnTouch,
                onToggle: () =>
                    s.update(() => s.startOnTouch = !s.startOnTouch),
              ),
              SettingsRow(
                icon: TablerIcons.book_2,
                label: l10n.settingsStylusReturnOnLift,
                toggle: s.returnOnLift,
                onToggle: () =>
                    s.update(() => s.returnOnLift = !s.returnOnLift),
              ),
              if (s.returnOnLift)
                SettingsRow(
                  icon: TablerIcons.clock,
                  label: l10n.settingsStylusReturnAfter,
                  value: l10n.settingsStylusReturnDelay(s.returnDelay),
                  onCycle: () => s.update(
                    () => s.returnDelay =
                        _delays[(_delays.indexOf(s.returnDelay) + 1) %
                            _delays.length],
                  ),
                ),
              SettingsRow(
                icon: TablerIcons.hand_finger,
                label: l10n.settingsStylusFingerDraws,
                toggle: s.fingerDraws,
                onToggle: () => s.update(() => s.fingerDraws = !s.fingerDraws),
              ),
              SettingsRow(
                icon: TablerIcons.hand_stop,
                label: l10n.settingsStylusLeftHanded,
                toggle: s.leftHanded,
                onToggle: () => s.update(() => s.leftHanded = !s.leftHanded),
              ),
            ],
          ),
          SettingsNote(l10n.settingsStylusNote),
        ],
      ),
    );
  }
}
