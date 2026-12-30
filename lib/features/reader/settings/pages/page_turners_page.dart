import 'package:flutter/services.dart';
import 'package:flutter_tabler_icons/flutter_tabler_icons.dart';
import 'package:material_ui/material_ui.dart';

import '../../../../core/enter_key.dart';
import '../../../../core/l10n/l10n.dart';
import '../../../../core/midi/midi_message.dart';
import '../../../../core/widgets/app_toast.dart';
import '../../../../core/widgets/choice_menu.dart';
import '../../../face/face_actions.dart';
import '../../../face/face_gesture.dart';
import '../../../face/face_settings.dart';
import '../../../face/face_turner.dart';
import '../../../midi/midi_hub.dart';
import '../app_prefs.dart';
import '../double_press.dart';
import '../reader_action_groups.dart';
import '../settings_rows.dart';
import 'action_group_rows.dart';
import 'page_turners/action_key_row.dart';
import 'page_turners/pedal_press.dart';
import 'page_turners/press_box.dart';
import 'page_turners/press_box_controller.dart';
import 'settings_controls.dart';

/// A time [ms] of Ignore double presses, as the row and its menu show it.
String _doublePress(AppLocalizations l10n, int ms) => ms == 0
    ? l10n.commonOff
    : l10n.settingsDoublePressSeconds(doublePressSeconds(l10n, ms));

/// Settings › Page turning › Page turners and shortcuts. At the top, the
/// [PressBox]: press a pedal or key to see what it does, then change or
/// remove it, or set up a left and a right pedal. MIDI is heard too, and
/// runs nothing while the page is open ([MidiHub.onPress]). Then Ignore
/// double presses ([DoublePress]). Below, every reader action on one line
/// with its keys; tap a line to open it, remove keys or Bind… a new one
/// (Escape cancels). The
/// grouped ones show once their group is open, as it is from the start if
/// one of them has a key. Then
/// the devices: pedals pair in system Bluetooth, MIDI opens its own page.
class PageTurnersPage extends StatefulWidget {
  const PageTurnersPage({this.onMidi, super.key});

  /// Opens Settings › MIDI.
  final VoidCallback? onMidi;

  @override
  State<PageTurnersPage> createState() => _PageTurnersPageState();
}

class _PageTurnersPageState extends State<PageTurnersPage> {
  final _bindings = InputBindings.shared;
  final _midi = MidiHub.shared;
  final _box = PressBoxController();
  final _focus = FocusNode(debugLabel: 'PageTurnersPage');

  /// The action whose line is open.
  ReaderAction? _open;

  /// The groups whose actions are listed.
  late final _openGroups = <ReaderActionGroup>{
    for (final a in ReaderAction.values)
      if (_bindings.keys[a]!.isNotEmpty ||
          _midi.bindings[a]!.isNotEmpty ||
          (_faceSupported && _facesFor(a).isNotEmpty))
        ?a.group,
  };

  /// The action whose Bind… waits for a key press.
  ReaderAction? _capturing;

  /// The open line's face gesture list is open.
  bool _pickingFace = false;

  final _face = FaceSettings.shared;

  /// Face gestures work here (Android and iOS); elsewhere they're hidden.
  final _faceSupported = FaceTurner.shared.supported;

  @override
  void initState() {
    super.initState();
    _midi.onPress = _onMidi;
  }

  @override
  void dispose() {
    if (_midi.onPress == _onMidi) _midi.onPress = null;
    _box.dispose();
    _focus.dispose();
    super.dispose();
  }

  void _onMidi(MidiMessage message, String? device) =>
      _heard(MidiPress(message, device: device));

  /// A press goes to the action waiting for one (Bind…), else to the box.
  void _heard(PedalPress press, [Duration? at]) {
    final action = _capturing;
    if (action == null) return _box.heard(press, at);
    if (press.locked) {
      showAppToast(context, context.l10n.settingsMidiPressLocked);
    } else {
      press.bind(action);
    }
    setState(() => _capturing = null);
  }

  KeyEventResult _onKey(FocusNode _, KeyEvent e) {
    if (e is KeyUpEvent) return KeyEventResult.ignored;
    final key = e.logicalKey;
    if (key == LogicalKeyboardKey.escape && _escape()) {
      return KeyEventResult.handled;
    }
    // Leave Escape (close), Tab (focus) and shortcuts to the app, and
    // Enter to a focused button.
    final keyboard = HardwareKeyboard.instance;
    if (key == LogicalKeyboardKey.escape ||
        key == LogicalKeyboardKey.tab ||
        keyboard.isControlPressed ||
        keyboard.isMetaPressed ||
        keyboard.isAltPressed ||
        enterIsForFocus(key)) {
      return KeyEventResult.ignored;
    }
    // Held down it's still one press; its repeats would move the focus.
    if (e is KeyDownEvent) {
      _heard(KeyPress(key), DoublePress.shared.timeOf(e));
    }
    return KeyEventResult.handled;
  }

  /// Escape ends what waits for a press first; false when nothing does.
  bool _escape() {
    if (_capturing != null) {
      setState(() => _capturing = null);
      return true;
    }
    if (_box.setup == null) return false;
    _endSetup();
    return true;
  }

  /// Ends the setup, as Cancel does, and says so unless it was done.
  void _endSetup() {
    final done = _box.setup?.step == PedalStep.done;
    _box.endSetup();
    if (!done) showAppToast(context, context.l10n.settingsPedalSetupCanceled);
    _focus.requestFocus();
  }

  void _undoSetup() {
    _box.undoSetup();
    showAppToast(context, context.l10n.settingsPedalSetupUndone);
    _focus.requestFocus();
  }

  void _toggleGroup(ReaderActionGroup g) => setState(() {
    if (_openGroups.add(g)) return;
    _openGroups.remove(g);
    if (_open?.group == g) _open = null;
    if (_capturing?.group == g) _capturing = null;
  });

  void _toggle(ReaderAction a) => setState(() {
    _open = _open == a ? null : a;
    _capturing = null;
    _pickingFace = false;
  });

  /// The face gestures set to run [a].
  List<FaceGesture> _facesFor(ReaderAction a) => [
    for (final g in FaceGesture.values)
      if (_face[g].action == a) g,
  ];

  void _setFace(FaceGesture g, ReaderAction? a) {
    _face.update(() => _face[g].action = a);
    setState(() => _pickingFace = false);
  }

  void _capture(ReaderAction a) {
    setState(() => _capturing = _capturing == a ? null : a);
    _focus.requestFocus();
  }

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final midi = _midi;
    final doubles = DoublePress.shared;
    return Focus(
      focusNode: _focus,
      autofocus: true,
      onKeyEvent: _onKey,
      child: ListenableBuilder(
        listenable: Listenable.merge([
          _bindings,
          midi,
          _focus,
          _face,
          _box,
          doubles,
          Restrictions.shared,
        ]),
        builder: (context, _) {
          final hitAction = _box.hit?.action;
          return Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              const SizedBox(height: 16),
              PressBox(
                box: _box,
                listening: _focus.hasFocus,
                onListen: _focus.requestFocus,
                onCancelSetup: _endSetup,
                onUndoSetup: _undoSetup,
              ),
              SettingsGroup(
                title: l10n.settingsGroupDoublePresses,
                rows: [
                  SettingsRow(
                    icon: TablerIcons.clock_pause,
                    label: l10n.settingsDoublePress,
                    value: _doublePress(l10n, doubles.milliseconds),
                    choices: MenuChoice.of(
                      DoublePress.choices,
                      current: doubles.milliseconds,
                      label: (ms) => _doublePress(l10n, ms),
                      hint: (ms) => ms == DoublePress.suggested
                          ? l10n.settingsDoublePressSuggestedHint
                          : null,
                      onPick: (ms) {
                        doubles.milliseconds = ms;
                        _focus.requestFocus();
                      },
                    ),
                  ),
                ],
              ),
              SettingsNote(l10n.settingsDoublePressNote),
              SettingsGroup(
                title: l10n.settingsGroupActions,
                rows: groupedActionRows(
                  actions: [
                    for (final a in ReaderAction.values)
                      // Only what works here, unless something is bound to
                      // it (to unbind it).
                      if (a.offered ||
                          _bindings.keys[a]!.isNotEmpty ||
                          midi.bindings[a]!.isNotEmpty)
                        a,
                  ],
                  open: _openGroups,
                  onToggle: _toggleGroup,
                  highlighted: hitAction,
                  row: (a) => ActionKeyRow(
                    action: a,
                    keys: _bindings.keys[a]!,
                    midi: midi.bindings[a]!,
                    midiLocked: midi.locked,
                    faces: _faceSupported ? _facesFor(a) : const [],
                    faceSupported: _faceSupported,
                    open: _open == a,
                    capturing: _capturing == a,
                    pickingFace: _open == a && _pickingFace,
                    highlighted: a == hitAction,
                    onTap: () => _toggle(a),
                    onCapture: () => _capture(a),
                    onUnbind: (k) => _bindings.unbind(a, k),
                    onUnbindMidi: (m) => midi.unbind(a, m),
                    onPickFace: () =>
                        setState(() => _pickingFace = !_pickingFace),
                    onAddFace: (g) => _setFace(g, a),
                    onRemoveFace: (g) => _setFace(g, null),
                  ),
                ),
              ),
              SettingsNote(l10n.settingsKeysNote),
              SettingsGroup(
                title: l10n.settingsGroupDevices,
                rows: [
                  SettingsRow(
                    icon: TablerIcons.bluetooth,
                    label: l10n.settingsKeyboardPedals,
                    value: l10n.settingsPairInBluetooth,
                    valueBelow: true,
                  ),
                  SettingsRow(
                    icon: TablerIcons.plug_connected,
                    label: l10n.settingsMidiDevices,
                    value: switch (midi.connected.length) {
                      0 => l10n.settingsMidiNoneConnected,
                      1 => midi.connected.first.name,
                      final n => l10n.settingsMidiConnectedCount(n),
                    },
                    opens: widget.onMidi != null,
                    onTap: widget.onMidi,
                  ),
                ],
              ),
            ],
          );
        },
      ),
    );
  }
}
