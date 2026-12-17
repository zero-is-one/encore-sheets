import 'dart:async';

import 'package:flutter_tabler_icons/flutter_tabler_icons.dart';
import 'package:material_ui/material_ui.dart';

import '../../../../core/l10n/l10n.dart';
import '../../../../core/midi/midi_backend.dart';
import '../../../../core/midi/midi_message.dart';
import '../../../../core/theme/encore_colors.dart';
import '../../../../core/theme/encore_theme.dart';
import '../../../../core/widgets/app_toast.dart';
import '../../../../core/widgets/encore_widgets.dart';
import '../../../face/face_actions.dart';
import '../../../midi/midi_hub.dart';
import '../app_prefs.dart';
import '../reader_action_groups.dart';
import '../settings_rows.dart';
import 'action_group_rows.dart';
import 'midi_unlock_button.dart';
import 'settings_controls.dart';

/// Settings › Page turning › MIDI: devices (connect, disconnect, scan for
/// Bluetooth MIDI), then every reader action with the MIDI messages bound
/// to it. Learn waits for the next press on any device; tapping a message
/// (or its ×) removes it, with Undo.
class MidiPage extends StatefulWidget {
  const MidiPage({super.key});

  @override
  State<MidiPage> createState() => _MidiPageState();
}

class _MidiPageState extends State<MidiPage> {
  final _hub = MidiHub.shared;

  /// The action waiting for a press.
  ReaderAction? _learning;

  /// The groups whose actions are listed: from the start, those with a
  /// message on one of them.
  late final _openGroups = <ReaderActionGroup>{
    for (final MapEntry(key: a, value: messages) in _hub.bindings.entries)
      if (messages.isNotEmpty) ?a.group,
  };

  void _toggleGroup(ReaderActionGroup g) {
    final closes = _openGroups.remove(g);
    if (!closes) _openGroups.add(g);
    // Nothing waits for a press out of sight.
    if (closes && _learning?.group == g) {
      _learning = null;
      _hub.cancelLearn();
    }
    setState(() {});
  }

  @override
  void initState() {
    super.initState();
    unawaited(_hub.refresh());
  }

  @override
  void dispose() {
    if (_learning != null) _hub.cancelLearn();
    super.dispose();
  }

  Future<void> _learn(ReaderAction a) async {
    if (_learning != null) {
      final same = _learning == a;
      _hub.cancelLearn();
      if (same) return;
    }
    setState(() => _learning = a);
    final m = await _hub.learn();
    if (!mounted || _learning != a) return;
    setState(() => _learning = null);
    if (m != null) _hub.bind(a, m);
  }

  /// Removes [m] from [a] at once; the toast's Undo binds it again.
  void _unbind(ReaderAction a, MidiMessage m) {
    _hub.unbind(a, m);
    final l10n = context.l10n;
    showUndoToast(
      context,
      l10n.settingsMidiRemoved(m.triggerLabel(l10n), a.label(l10n)),
      () => _hub.bind(a, m),
    );
  }

  @override
  Widget build(BuildContext context) => ListenableBuilder(
    listenable: Listenable.merge([_hub, Restrictions.shared]),
    builder: (context, _) => Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        SettingsGroup(
          title: context.l10n.settingsGroupDevices,
          rows: [
            for (final d in _hub.devices) _deviceRow(d),
            if (_hub.devices.isEmpty)
              SettingsRow(
                icon: TablerIcons.plug_x,
                label: context.l10n.settingsMidiNoDevices,
              ),
            // Hidden where Bluetooth MIDI can't work (Windows), or MIDI
            // isn't available at all.
            if (_hub.bluetoothSupported)
              SettingsRow(
                icon: TablerIcons.radar,
                label: _hub.scanning
                    ? context.l10n.settingsMidiScanning
                    : context.l10n.settingsMidiBluetooth,
                action: _hub.scanning
                    ? context.l10n.settingsMidiStopScan
                    : context.l10n.settingsMidiScan,
                onTap: () => unawaited(_hub.scan()),
              ),
          ],
        ),
        if (_hub.error case final e?) SettingsNote(e.message(context.l10n)),
        if (_hub.locked) ...[
          SettingsNote(context.l10n.settingsMidiLocked),
          const MidiUnlockButton(),
        ],
        ..._actions(),
        SettingsNote(
          _hub.bluetoothSupported
              ? context.l10n.settingsMidiNote
              : context.l10n.settingsMidiNoteNoBluetooth,
        ),
      ],
    ),
  );

  /// Every action with its Learn chip once a device is connected. With
  /// none, Learn has nothing to listen to: only the actions that already
  /// have messages (to remove them), and a note to connect one.
  List<Widget> _actions() {
    final live = _hub.connected.isNotEmpty;
    final locked = _hub.locked;
    final actions = [
      for (final a in ReaderAction.values)
        if ((live && !locked && a.offered) || _hub.bindings[a]!.isNotEmpty) a,
    ];
    return [
      if (actions.isNotEmpty)
        SettingsGroup(
          title: context.l10n.settingsGroupActions,
          rows: groupedActionRows(
            actions: actions,
            open: _openGroups,
            onToggle: _toggleGroup,
            row: (a) => _actionRow(a, edit: !locked, learn: live),
          ),
        ),
      if (!live && !locked)
        SettingsNote(context.l10n.settingsMidiConnectToLearn),
    ];
  }

  Widget _deviceRow(MidiDeviceInfo d) => SettingsRow(
    icon: d.bluetooth ? TablerIcons.bluetooth : TablerIcons.piano,
    label: d.name,
    value: d.connected ? context.l10n.settingsMidiConnected : null,
    action: d.connected
        ? context.l10n.settingsMidiDisconnect
        : context.l10n.settingsMidiConnect,
    onTap: () => unawaited(d.connected ? _hub.disconnect(d) : _hub.connect(d)),
  );

  /// [a] with its messages; with [edit] (not locked by Restrictions) each
  /// removes itself when tapped, and with [learn] a Learn chip follows.
  Widget _actionRow(ReaderAction a, {required bool edit, required bool learn}) {
    final waiting = _learning == a;
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 9),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Padding(
            padding: const EdgeInsets.only(top: 6),
            child: SizedBox(
              width: 130,
              child: Text(
                a.label(context.l10n),
                style: EncoreText.sans(size: TextSize.body),
              ),
            ),
          ),
          Expanded(
            child: Wrap(
              spacing: 6,
              runSpacing: 6,
              alignment: WrapAlignment.end,
              children: [
                for (final m in _hub.bindings[a]!)
                  _Chip(
                    label: m.triggerLabel(context.l10n),
                    removeLabel: edit
                        ? context.l10n.settingsMidiRemove(
                            m.triggerLabel(context.l10n),
                          )
                        : null,
                    onTap: edit ? () => _unbind(a, m) : null,
                  ),
                if (edit && learn)
                  _Chip(
                    label: waiting
                        ? context.l10n.settingsMidiWaiting
                        : context.l10n.settingsMidiLearn,
                    amber: true,
                    onTap: () => unawaited(_learn(a)),
                  ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _Chip extends StatelessWidget {
  const _Chip({
    required this.label,
    required this.onTap,
    this.amber = false,
    this.removeLabel,
  });

  final String label;

  /// Null: shown only (locked by Restrictions).
  final VoidCallback? onTap;
  final bool amber;

  /// For a bound message: "Remove Note 60", its tooltip and screen-reader
  /// name; the chip then shows an ×.
  final String? removeLabel;

  @override
  Widget build(BuildContext context) => SizedBox(
    height: 40,
    child: Tap(
      onTap: onTap,
      radius: 10,
      tooltip: removeLabel,
      color: amber
          ? EncoreColors.amber.withValues(alpha: 0.14)
          : EncoreColors.fillRaised,
      child: Padding(
        padding: EdgeInsetsDirectional.only(
          start: 12,
          end: removeLabel == null ? 12 : 8,
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(
              label,
              style: EncoreText.sans(
                size: TextSize.footnote,
                weight: FontWeight.w500,
                color: amber ? EncoreColors.amber : Colors.white,
              ),
            ),
            if (removeLabel != null) ...[
              const SizedBox(width: 6),
              AppIcon(
                TablerIcons.x,
                size: 14,
                color: EncoreColors.textTertiary,
              ),
            ],
          ],
        ),
      ),
    ),
  );
}
