import 'dart:async';

import 'package:flutter_tabler_icons/flutter_tabler_icons.dart';
import 'package:material_ui/material_ui.dart';

import '../../../../core/l10n/l10n.dart';
import '../../../../core/widgets/choice_menu.dart';
import '../../annotation/stylus/pencil_gestures.dart';
import '../app_prefs.dart';
import '../settings_rows.dart';
import '../stylus_actions.dart';
import 'gesture_action_row.dart';
import 'settings_controls.dart';

/// Settings › Annotation › Stylus: tilt, the Apple Pencil's double-tap and
/// squeeze (where the device senses them) and the side button, starting
/// markup when the stylus touches the page and returning to reading when
/// it lifts, and the hand (whether a finger draws, left-handed).
class StylusPage extends StatefulWidget {
  const StylusPage({super.key});

  @override
  State<StylusPage> createState() => _StylusPageState();
}

class _StylusPageState extends State<StylusPage> {
  static const _delays = [1, 3, 5];

  /// Back from the iPad's settings, what they say may have changed.
  late final AppLifecycleListener _life;

  @override
  void initState() {
    super.initState();
    unawaited(PencilGestures.shared.refresh());
    _life = AppLifecycleListener(
      onResume: () => unawaited(PencilGestures.shared.refresh()),
    );
  }

  @override
  void dispose() {
    _life.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final s = StylusPrefs.shared;
    final pencil = PencilGestures.shared;
    return ListenableBuilder(
      listenable: Listenable.merge([s, pencil]),
      builder: (context, _) => Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          SettingsGroup(
            title: l10n.settingsGroupPen,
            rows: [
              SettingsRow(
                icon: TablerIcons.angle,
                label: l10n.settingsStylusTilt,
                toggle: s.tilt,
                onToggle: () => s.update(() => s.tilt = !s.tilt),
              ),
              for (final g in PencilGesture.values)
                if (pencil.supported.contains(g))
                  GestureActionRow(
                    icon: switch (g) {
                      PencilGesture.doubleTap => TablerIcons.hand_click,
                      PencilGesture.squeeze => TablerIcons.hand_grab,
                    },
                    title: switch (g) {
                      PencilGesture.doubleTap => l10n.settingsStylusDoubleTap,
                      PencilGesture.squeeze => l10n.settingsStylusSqueeze,
                    },
                    action: s.pencil[g],
                    options: StylusAction.forPencil,
                    // Following the iPad, it says what that comes to.
                    label: (a) => a == StylusAction.ipadSetting
                        ? l10n.settingsStylusIpadSetting(
                            g.onIpad(pencil.preferred[g])?.label(l10n) ??
                                l10n.faceDoesNothing,
                          )
                        : a.label(l10n),
                    onPick: (a) => s.update(
                      () => a == null ? s.pencil.remove(g) : s.pencil[g] = a,
                    ),
                  ),
              GestureActionRow(
                icon: TablerIcons.click,
                title: l10n.settingsStylusSideButton,
                action: s.button,
                options: StylusAction.forButton,
                label: (a) => a.label(l10n),
                onPick: (a) => s.update(() => s.button = a),
              ),
            ],
          ),
          if (pencil.supported.isNotEmpty)
            SettingsNote(l10n.settingsStylusPencilNote),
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
                  choices: MenuChoice.of(
                    _delays,
                    current: s.returnDelay,
                    label: l10n.settingsStylusReturnDelay,
                    onPick: (v) => s.update(() => s.returnDelay = v),
                  ),
                ),
            ],
          ),
          SettingsGroup(
            title: l10n.settingsGroupHand,
            rows: [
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
