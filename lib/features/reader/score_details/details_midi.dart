import 'dart:async';

import 'package:flutter_tabler_icons/flutter_tabler_icons.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/theme/encore_colors.dart';
import '../../../core/theme/encore_theme.dart';
import '../../../core/widgets/encore_widgets.dart';
import 'details_midi_parts.dart';
import 'midi_message.dart';

/// MIDI pane of the score details: the output device, the messages sent
/// when the score opens (added from presets or saved presets), and the
/// message that opens this score when received (learned from the device).
/// Kept in memory only; learning is simulated and nothing is sent.
class DetailsMidi extends StatefulWidget {
  const DetailsMidi({
    this.learnDelay = const Duration(milliseconds: 1500),
    super.key,
  });

  /// How long "Learn" waits before the simulated message arrives.
  final Duration learnDelay;

  static const devices = [
    'Roland FP-30X (Bluetooth)',
    'Network session',
    'None',
  ];

  /// Saved presets: name and the message each applies.
  static const savedPresets = [
    ('Piano 1', MidiMessage(MidiKind.programChange)),
    ('Strings', MidiMessage(MidiKind.programChange, value: 48)),
    ('Organ', MidiMessage(MidiKind.programChange, value: 19)),
  ];

  /// The simulated message "Learn" hears.
  static const learnedSample = MidiMessage(MidiKind.programChange, value: 12);

  @override
  State<DetailsMidi> createState() => _DetailsMidiState();
}

class _DetailsMidiState extends State<DetailsMidi> {
  String _device = DetailsMidi.devices.first;
  final List<MidiMessage> _messages = [
    MidiMessage.preset(MidiKind.programChange),
  ];
  bool _adding = false;
  MidiMessage? _trigger;
  Timer? _learning;

  void _add(MidiMessage m) => setState(() {
    _messages.add(m);
    _adding = false;
  });

  void _learn() {
    if (_learning != null) {
      _learning!.cancel();
      setState(() => _learning = null);
      return;
    }
    setState(() {
      _learning = Timer(widget.learnDelay, () {
        setState(() {
          _learning = null;
          _trigger = DetailsMidi.learnedSample;
        });
      });
    });
  }

  @override
  void dispose() {
    _learning?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final learning = _learning != null;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        const MidiHeading('Output'),
        Wrap(
          spacing: 6,
          runSpacing: 6,
          children: [
            for (final d in DetailsMidi.devices)
              MidiChip(
                icon: switch (d) {
                  'None' => TablerIcons.plug_x,
                  'Network session' => TablerIcons.wifi,
                  _ => TablerIcons.bluetooth,
                },
                label: d,
                on: d == _device,
                onTap: () => setState(() => _device = d),
              ),
          ],
        ),
        const MidiHeading('When this score opens, send'),
        if (_messages.isEmpty)
          Padding(
            padding: const EdgeInsets.symmetric(vertical: 12),
            child: Text(
              'Nothing yet',
              style: EncoreText.sans(size: 13, color: EncoreColors.white(0.4)),
            ),
          ),
        for (final (i, m) in _messages.indexed)
          MidiMessageRow(
            message: m,
            onRemove: () => setState(() => _messages.removeAt(i)),
          ),
        const SizedBox(height: 10),
        Row(
          children: [
            SoftButton(
              icon: _adding ? TablerIcons.x : TablerIcons.plus,
              label: _adding ? 'Cancel' : 'Add message',
              height: 34,
              radius: 17,
              fontSize: 12.5,
              horizontal: 14,
              active: _adding,
              onTap: () => setState(() => _adding = !_adding),
            ),
          ],
        ),
        if (_adding)
          Padding(
            padding: const EdgeInsets.only(top: 8),
            child: Wrap(
              spacing: 6,
              runSpacing: 6,
              children: [
                for (final k in MidiKind.values)
                  MidiChip(
                    label: k.label,
                    detail: MidiMessage.preset(k).hex,
                    onTap: () => _add(MidiMessage.preset(k)),
                  ),
              ],
            ),
          ),
        const MidiHeading('Saved presets'),
        Wrap(
          spacing: 6,
          runSpacing: 6,
          children: [
            for (final (name, m) in DetailsMidi.savedPresets)
              MidiChip(
                icon: TablerIcons.bookmark,
                label: name,
                on: _messages.length == 1 && _messages.first.hex == m.hex,
                onTap: () => setState(
                  () => _messages
                    ..clear()
                    ..add(m),
                ),
              ),
          ],
        ),
        const MidiHeading('Open this score when received'),
        Row(
          children: [
            SizedBox(
              width: 22,
              child: AppIcon(
                TablerIcons.antenna,
                size: 13,
                color: learning ? EncoreColors.amber : EncoreColors.white(0.55),
              ),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    learning
                        ? 'Waiting for a MIDI message…'
                        : _trigger?.label ?? 'Not set',
                    style: EncoreText.sans(
                      size: 13.5,
                      color: learning
                          ? EncoreColors.amber
                          : _trigger == null
                          ? EncoreColors.white(0.4)
                          : Colors.white,
                    ),
                  ),
                  if (!learning && _trigger != null)
                    Text(
                      _trigger!.hex,
                      style: EncoreText.sans(
                        size: 11.5,
                        color: EncoreColors.white(0.45),
                      ),
                    ),
                ],
              ),
            ),
            if (_trigger != null && !learning)
              Padding(
                padding: const EdgeInsets.only(right: 6),
                child: RoundIconButton(
                  icon: TablerIcons.x,
                  size: 30,
                  iconSize: 11,
                  background: EncoreColors.white(0.07),
                  onTap: () => setState(() => _trigger = null),
                ),
              ),
            SoftButton(
              icon: learning ? TablerIcons.x : TablerIcons.ear,
              label: learning ? 'Cancel' : 'Learn',
              height: 34,
              radius: 17,
              fontSize: 12.5,
              horizontal: 14,
              active: learning,
              onTap: _learn,
            ),
          ],
        ),
      ],
    );
  }
}
