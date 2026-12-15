import 'package:flutter/services.dart';
import 'package:flutter_tabler_icons/flutter_tabler_icons.dart';
import 'package:material_ui/material_ui.dart';

import '../../../../core/l10n/l10n.dart';
import '../../../face/face_actions.dart';
import '../../../face/face_gesture.dart';
import '../../../face/face_settings.dart';
import '../../../face/face_turner.dart';
import '../../../midi/midi_hub.dart';
import '../app_prefs.dart';
import '../reader_action_groups.dart';
import '../settings_rows.dart';
import 'action_group_rows.dart';
import 'page_turners/action_key_row.dart';
import 'page_turners/key_finder.dart';
import 'settings_controls.dart';

/// Settings › Page turning › Page turners and shortcuts. At the top, the
/// [KeyFinder]: press a pedal or key to see what it does, then change or
/// remove it. Below, every reader action on one line with its keys; tap a
/// line to open it, remove keys or Bind… a new one (Escape cancels). The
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
  final _focus = FocusNode(debugLabel: 'PageTurnersPage');

  /// The action whose line is open.
  ReaderAction? _open;

  /// The groups whose actions are listed.
  late final _openGroups = <ReaderActionGroup>{
    for (final a in ReaderAction.values)
      if (_bindings.keys[a]!.isNotEmpty ||
          (_faceSupported && _facesFor(a).isNotEmpty))
        ?a.group,
  };

  /// The action whose Bind… waits for a key press.
  ReaderAction? _capturing;

  /// The last key pressed in the finder.
  LogicalKeyboardKey? _hit;

  /// The finder's action list for [_hit] is open.
  bool _picking = false;

  /// The open line's face gesture list is open.
  bool _pickingFace = false;

  final _face = FaceSettings.shared;

  /// Face gestures work here (Android and iOS); elsewhere they're hidden.
  final _faceSupported = FaceTurner.shared.supported;

  @override
  void dispose() {
    _focus.dispose();
    super.dispose();
  }

  ReaderAction? _actionFor(LogicalKeyboardKey key) {
    for (final e in _bindings.keys.entries) {
      if (e.value.contains(key)) return e.key;
    }
    return null;
  }

  KeyEventResult _onKey(FocusNode _, KeyEvent e) {
    if (e is! KeyDownEvent) return KeyEventResult.ignored;
    final key = e.logicalKey;
    if (_capturing case final action?) {
      if (key != LogicalKeyboardKey.escape) _bindings.bind(action, key);
      setState(() => _capturing = null);
      return KeyEventResult.handled;
    }
    // Leave Escape (close), Tab (focus) and shortcuts to the app.
    final keyboard = HardwareKeyboard.instance;
    if (key == LogicalKeyboardKey.escape ||
        key == LogicalKeyboardKey.tab ||
        keyboard.isControlPressed ||
        keyboard.isMetaPressed ||
        keyboard.isAltPressed) {
      return KeyEventResult.ignored;
    }
    setState(() {
      _hit = key;
      _picking = false;
    });
    return KeyEventResult.handled;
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

  void _pick(ReaderAction a) {
    _bindings.bind(a, _hit!);
    setState(() => _picking = false);
    _focus.requestFocus();
  }

  void _removeHit() {
    final key = _hit!;
    if (_actionFor(key) case final a?) _bindings.unbind(a, key);
    setState(() => _picking = false);
    _focus.requestFocus();
  }

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final midi = MidiHub.shared;
    return Focus(
      focusNode: _focus,
      autofocus: true,
      onKeyEvent: _onKey,
      child: ListenableBuilder(
        listenable: Listenable.merge([_bindings, midi, _focus, _face]),
        builder: (context, _) {
          final hitAction = _hit == null ? null : _actionFor(_hit!);
          return Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              const SizedBox(height: 16),
              KeyFinder(
                listening: _focus.hasFocus,
                hit: _hit,
                hitAction: hitAction,
                picking: _picking,
                onListen: _focus.requestFocus,
                onChange: () => setState(() => _picking = !_picking),
                onRemove: _removeHit,
                onPick: _pick,
              ),
              SettingsGroup(
                title: l10n.settingsGroupActions,
                rows: groupedActionRows(
                  actions: [
                    for (final a in ReaderAction.values)
                      // Only what works here, unless keys are bound to it
                      // (to unbind them).
                      if (a.offered || _bindings.keys[a]!.isNotEmpty) a,
                  ],
                  open: _openGroups,
                  onToggle: _toggleGroup,
                  highlighted: hitAction,
                  row: (a) => ActionKeyRow(
                    action: a,
                    keys: _bindings.keys[a]!,
                    faces: _faceSupported ? _facesFor(a) : const [],
                    faceSupported: _faceSupported,
                    open: _open == a,
                    capturing: _capturing == a,
                    pickingFace: _open == a && _pickingFace,
                    highlighted: _hit != null && a == hitAction,
                    onTap: () => _toggle(a),
                    onCapture: () => _capture(a),
                    onUnbind: (k) => _bindings.unbind(a, k),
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
