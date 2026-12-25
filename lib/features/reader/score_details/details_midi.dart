import 'dart:async';

import 'package:flutter_tabler_icons/flutter_tabler_icons.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/l10n/l10n.dart';
import '../../../core/midi/midi_message.dart';
import '../../../core/theme/encore_colors.dart';
import '../../../core/theme/encore_theme.dart';
import '../../../core/widgets/encore_widgets.dart';
import '../../midi/midi_hub.dart';
import '../settings/app_prefs.dart';
import '../settings/pages/midi_unlock_button.dart';
import 'details_midi_parts.dart';
import 'details_midi_trigger.dart';

/// Saved presets: a name and the message each applies.
enum SavedMidiPreset {
  piano(MidiMessage(MidiKind.programChange)),
  strings(MidiMessage(MidiKind.programChange, value: 48)),
  organ(MidiMessage(MidiKind.programChange, value: 19));

  const SavedMidiPreset(this.message);
  final MidiMessage message;

  String label(AppLocalizations l10n) => switch (this) {
    piano => l10n.detailsMidiPresetPiano,
    strings => l10n.detailsMidiPresetStrings,
    organ => l10n.detailsMidiPresetOrgan,
  };
}

/// MIDI pane of the score details: where the messages go (every connected
/// device, or one), the messages sent each time the score opens (added
/// from presets or saved presets), and the message that opens this score
/// when received (learned from a device). Saved in [MidiHub]. Locked by
/// Restrictions' connections lock: shown, but not changed.
class DetailsMidi extends StatefulWidget {
  const DetailsMidi({required this.scoreId, super.key});

  final int scoreId;

  @override
  State<DetailsMidi> createState() => _DetailsMidiState();
}

class _DetailsMidiState extends State<DetailsMidi> {
  final _hub = MidiHub.shared;

  /// As the hub has it now: a sync puts another in its place.
  ScoreMidi get _midi => _hub.of(widget.scoreId);
  bool _adding = false;

  /// This pane started the hub's Learn.
  bool _learning = false;

  void _edit(VoidCallback change) {
    change();
    _hub.changed();
  }

  Future<void> _learn() async {
    if (_learning) return _hub.cancelLearn();
    setState(() => _learning = true);
    final m = await _hub.learn();
    if (!mounted) return;
    setState(() => _learning = false);
    if (m != null) _edit(() => _midi.trigger = m);
  }

  @override
  void dispose() {
    if (_learning) _hub.cancelLearn();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => ListenableBuilder(
    listenable: Listenable.merge([_hub, Restrictions.shared]),
    builder: (context, _) {
      if (!_hub.locked) return _content();
      return Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(
            context.l10n.detailsMidiLocked,
            style: EncoreText.sans(
              size: TextSize.callout,
              color: EncoreColors.textMuted,
            ),
          ),
          const MidiUnlockButton(),
          IgnorePointer(child: Opacity(opacity: 0.5, child: _content())),
        ],
      );
    },
  );

  Widget _content() {
    final names = {for (final d in _hub.connected) d.name, ?_midi.output};
    final l10n = context.l10n;
    final muted = EncoreText.sans(
      size: TextSize.callout,
      color: EncoreColors.textMuted,
    );
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        MidiHeading(l10n.detailsMidiOutput),
        Wrap(
          spacing: 6,
          runSpacing: 6,
          children: [
            MidiChip(
              icon: TablerIcons.plug_connected,
              label: l10n.detailsMidiAllConnected,
              on: _midi.output == null,
              onTap: () => _edit(() => _midi.output = null),
            ),
            for (final n in names)
              MidiChip(
                icon: TablerIcons.piano,
                label: n,
                on: _midi.output == n,
                onTap: () => _edit(() => _midi.output = n),
              ),
          ],
        ),
        if (_hub.connected.isEmpty)
          Padding(
            padding: const EdgeInsets.only(top: 8),
            child: Text(l10n.detailsMidiNoDevice, style: muted),
          ),
        MidiHeading(l10n.detailsMidiOnOpen),
        if (_midi.messages.isEmpty)
          Padding(
            padding: const EdgeInsets.symmetric(vertical: 12),
            child: Text(l10n.detailsMidiNothingYet, style: muted),
          ),
        for (final (i, m) in _midi.messages.indexed)
          MidiMessageRow(
            message: m,
            onRemove: () => _edit(() => _midi.messages.removeAt(i)),
          ),
        const SizedBox(height: 10),
        Row(
          children: [
            SoftButton(
              icon: _adding ? TablerIcons.x : TablerIcons.plus,
              label: _adding ? l10n.commonCancel : l10n.detailsMidiAddMessage,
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
                    label: k.label(l10n),
                    detail: MidiMessage.preset(k).hex,
                    onTap: () {
                      setState(() => _adding = false);
                      _edit(() => _midi.messages.add(MidiMessage.preset(k)));
                    },
                  ),
              ],
            ),
          ),
        MidiHeading(l10n.detailsMidiSavedPresets),
        Wrap(
          spacing: 6,
          runSpacing: 6,
          children: [
            for (final p in SavedMidiPreset.values)
              MidiChip(
                icon: TablerIcons.bookmark,
                label: p.label(l10n),
                on:
                    _midi.messages.length == 1 &&
                    _midi.messages.first == p.message,
                onTap: () => _edit(
                  () => _midi.messages
                    ..clear()
                    ..add(p.message),
                ),
              ),
          ],
        ),
        MidiHeading(l10n.detailsMidiTriggerHeading),
        MidiTriggerRow(
          trigger: _midi.trigger,
          learning: _learning,
          onLearn: () => unawaited(_learn()),
          onClear: () => _edit(() => _midi.trigger = null),
        ),
      ],
    );
  }
}
