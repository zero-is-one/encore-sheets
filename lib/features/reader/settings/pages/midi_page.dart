import 'dart:async';

import 'package:flutter_tabler_icons/flutter_tabler_icons.dart';
import 'package:material_ui/material_ui.dart';

import '../../../../core/midi/midi_backend.dart';
import '../../../../core/theme/encore_colors.dart';
import '../../../../core/theme/encore_theme.dart';
import '../../../../core/widgets/encore_widgets.dart';
import '../../../midi/midi_hub.dart';
import '../app_prefs.dart';
import '../settings_rows.dart';
import 'settings_controls.dart';

/// Settings › General › MIDI: devices (connect, disconnect, scan for
/// Bluetooth MIDI), then every reader action with the MIDI messages bound
/// to it. Learn waits for the next press on any device; tapping a message
/// removes it.
class MidiPage extends StatefulWidget {
  const MidiPage({super.key});

  @override
  State<MidiPage> createState() => _MidiPageState();
}

class _MidiPageState extends State<MidiPage> {
  final _hub = MidiHub.shared;

  /// The action waiting for a press.
  ReaderAction? _learning;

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

  @override
  Widget build(BuildContext context) => ListenableBuilder(
    listenable: _hub,
    builder: (context, _) => Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        SettingsGroup(
          title: 'DEVICES',
          rows: [
            for (final d in _hub.devices) _deviceRow(d),
            if (_hub.devices.isEmpty)
              const SettingsRow(
                icon: TablerIcons.plug_x,
                label: 'No MIDI devices found',
              ),
            SettingsRow(
              icon: TablerIcons.radar,
              label: _hub.scanning
                  ? 'Looking for Bluetooth MIDI…'
                  : 'Bluetooth MIDI devices',
              action: _hub.scanning ? 'Stop' : 'Scan',
              onTap: () => unawaited(_hub.scan()),
            ),
          ],
        ),
        if (_hub.error case final e?) SettingsNote(e),
        SettingsGroup(
          title: 'ACTIONS',
          rows: [for (final a in ReaderAction.values) _actionRow(a)],
        ),
        const SettingsNote(
          'USB devices appear when plugged in. Put Bluetooth devices in '
          'pairing mode, then Scan. Connected devices reconnect next time. '
          'To send a patch change when a score opens, or open a score from '
          'a MIDI message, use the score\'s details › MIDI.',
        ),
      ],
    ),
  );

  Widget _deviceRow(MidiDeviceInfo d) => SettingsRow(
    icon: d.bluetooth ? TablerIcons.bluetooth : TablerIcons.piano,
    label: d.name,
    value: d.connected ? 'Connected' : null,
    action: d.connected ? 'Disconnect' : 'Connect',
    onTap: () => unawaited(d.connected ? _hub.disconnect(d) : _hub.connect(d)),
  );

  Widget _actionRow(ReaderAction a) {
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
              child: Text(a.label, style: EncoreText.sans(size: 14)),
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
                    label: m.triggerLabel,
                    onTap: () => _hub.unbind(a, m),
                  ),
                _Chip(
                  label: waiting ? 'Press on the device…' : 'Learn…',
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
  const _Chip({required this.label, required this.onTap, this.amber = false});

  final String label;
  final VoidCallback onTap;
  final bool amber;

  @override
  Widget build(BuildContext context) => SizedBox(
    height: 30,
    child: Tap(
      onTap: onTap,
      radius: 8,
      color: amber
          ? EncoreColors.amber.withValues(alpha: 0.14)
          : EncoreColors.white(0.08),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 10),
        child: Center(
          widthFactor: 1,
          child: Text(
            label,
            style: EncoreText.sans(
              size: 12.5,
              weight: FontWeight.w500,
              color: amber ? EncoreColors.amber : Colors.white,
            ),
          ),
        ),
      ),
    ),
  );
}
