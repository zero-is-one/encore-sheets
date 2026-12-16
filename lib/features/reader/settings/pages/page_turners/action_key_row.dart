import 'package:flutter/services.dart';
import 'package:flutter_tabler_icons/flutter_tabler_icons.dart';
import 'package:material_ui/material_ui.dart';

import '../../../../../core/l10n/l10n.dart';
import '../../../../../core/midi/midi_message.dart';
import '../../../../../core/theme/encore_colors.dart';
import '../../../../../core/theme/encore_theme.dart';
import '../../../../../core/widgets/encore_widgets.dart';
import '../../../../face/face_gesture.dart';
import '../../app_prefs.dart';
import 'key_chip.dart';

/// One reader action on the Page turners page. Closed, it is a single line:
/// the label and up to [_shown] of its keys, MIDI messages and face
/// gestures, then "+n" for the rest. Tapped open, it lists them all (tap
/// one to remove it), Bind…, which waits for the next key, pedal or MIDI
/// press, and Face gesture…, which lists the gestures to choose from.
class ActionKeyRow extends StatelessWidget {
  const ActionKeyRow({
    required this.action,
    required this.keys,
    required this.midi,
    required this.midiLocked,
    required this.faces,
    required this.faceSupported,
    required this.open,
    required this.capturing,
    required this.pickingFace,
    required this.highlighted,
    required this.onTap,
    required this.onCapture,
    required this.onUnbind,
    required this.onUnbindMidi,
    required this.onPickFace,
    required this.onAddFace,
    required this.onRemoveFace,
    super.key,
  });

  final ReaderAction action;
  final List<LogicalKeyboardKey> keys;
  final List<MidiMessage> midi;

  /// Restrictions lock MIDI setup: [midi] shows but can't be removed.
  final bool midiLocked;

  /// The face gestures set to run [action].
  final List<FaceGesture> faces;

  /// Face gestures work on this device; without them Face gesture… is
  /// hidden.
  final bool faceSupported;

  final bool open;

  /// Bind… is waiting for a key press.
  final bool capturing;

  /// The face gesture list is open.
  final bool pickingFace;

  /// The key just pressed in the finder runs this action.
  final bool highlighted;

  final VoidCallback onTap;
  final VoidCallback onCapture;
  final ValueChanged<LogicalKeyboardKey> onUnbind;
  final ValueChanged<MidiMessage> onUnbindMidi;
  final VoidCallback onPickFace;
  final ValueChanged<FaceGesture> onAddFace;
  final ValueChanged<FaceGesture> onRemoveFace;

  static const _shown = 2;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        SizedBox(
          height: 44,
          child: Tap(
            onTap: onTap,
            radius: 14,
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 14),
              child: Row(
                children: [
                  Expanded(
                    child: Text(
                      action.label(l10n),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: EncoreText.sans(
                        size: TextSize.body,
                        color: highlighted ? EncoreColors.amber : null,
                        weight: highlighted ? FontWeight.w600 : FontWeight.w400,
                      ),
                    ),
                  ),
                  if (!open) ..._summary(l10n),
                  const SizedBox(width: 8),
                  AnimatedRotation(
                    turns: open ? 0.25 : 0,
                    duration: const Duration(milliseconds: 150),
                    child: AppIcon(
                      TablerIcons.chevron_right,
                      size: 11,
                      color: EncoreColors.iconFaint,
                      directional: true,
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
        if (open) _editor(l10n),
      ],
    );
  }

  Widget _editor(AppLocalizations l10n) => Padding(
    padding: const EdgeInsets.fromLTRB(14, 0, 14, 12),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      spacing: 10,
      children: [
        Wrap(
          spacing: 6,
          runSpacing: 6,
          children: [
            for (final k in keys)
              KeyChip(
                label: keyName(k, l10n),
                removable: true,
                onTap: () => onUnbind(k),
              ),
            for (final m in midi)
              KeyChip(
                label: m.triggerLabel(l10n),
                icon: midiLocked ? TablerIcons.lock : TablerIcons.piano,
                removable: !midiLocked,
                onTap: midiLocked ? null : () => onUnbindMidi(m),
              ),
            for (final g in faces)
              KeyChip(
                label: g.label(l10n),
                icon: g.icon,
                removable: true,
                onTap: () => onRemoveFace(g),
              ),
            KeyChip(
              label: capturing ? l10n.settingsBindPress : l10n.settingsBind,
              amber: true,
              onTap: onCapture,
            ),
            if (faceSupported)
              KeyChip(
                label: l10n.settingsFaceGestureAdd,
                icon: TablerIcons.face_id,
                amber: true,
                onTap: onPickFace,
              ),
          ],
        ),
        if (faceSupported && pickingFace) _facePicker(l10n),
      ],
    ),
  );

  /// The gestures not yet on this action. Picking one moves it here from
  /// any other action.
  Widget _facePicker(AppLocalizations l10n) => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    spacing: 8,
    children: [
      Text(
        l10n.settingsFaceGesturePick,
        style: EncoreText.sans(
          size: TextSize.footnote,
          color: EncoreColors.textTertiary,
        ),
      ),
      Wrap(
        spacing: 6,
        runSpacing: 6,
        children: [
          for (final g in FaceGesture.values)
            if (!faces.contains(g))
              KeyChip(
                label: g.label(l10n),
                icon: g.icon,
                onTap: () => onAddFace(g),
              ),
        ],
      ),
    ],
  );

  List<Widget> _summary(AppLocalizations l10n) {
    final caps = <Widget>[
      for (final k in keys) KeyCap(keyName(k, l10n)),
      for (final m in midi) KeyCap(m.triggerLabel(l10n), midi: true),
      for (final g in faces) KeyCap.face(g.label(l10n), g.icon),
    ];
    if (caps.isEmpty) {
      return [
        Text(
          '—',
          style: EncoreText.sans(
            size: TextSize.callout,
            color: EncoreColors.textMuted,
          ),
        ),
      ];
    }
    return [
      for (final c in caps.take(_shown)) ...[const SizedBox(width: 4), c],
      if (caps.length > _shown) ...[
        const SizedBox(width: 4),
        KeyCap(l10n.settingsKeysMore(caps.length - _shown), faint: true),
      ],
    ];
  }
}
