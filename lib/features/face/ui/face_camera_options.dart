import 'package:flutter_tabler_icons/flutter_tabler_icons.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/l10n/l10n.dart';
import '../../reader/settings/pages/settings_controls.dart';
import '../../reader/settings/settings_rows.dart';
import '../face_settings.dart';

/// Face gestures › Camera: image quality, how often frames are checked,
/// where detection runs and the external camera. Each takes effect at once.
class FaceCameraOptions extends StatelessWidget {
  const FaceCameraOptions({required this.settings, super.key});

  final FaceSettings settings;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final s = settings;
    return SingleChildScrollView(
      padding: const EdgeInsets.fromLTRB(20, 0, 20, 24),
      child: Align(
        alignment: AlignmentDirectional.topStart,
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 620),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              SettingsBlock(
                title: l10n.faceQuality,
                child: ChoiceChips<FaceCameraQuality>(
                  options: FaceCameraQuality.values,
                  selected: s.quality,
                  label: (q) => q.label(l10n),
                  onSelect: (q) => s.update(() => s.quality = q),
                ),
              ),
              SettingsNote(l10n.faceQualityNote),
              SettingsBlock(
                title: l10n.faceFrameGap,
                child: SettingsSlider(
                  label: l10n.faceFrameGapLabel,
                  value: s.frameGap.toDouble(),
                  min: 0,
                  max: FaceSettings.maxFrameGap.toDouble(),
                  valueLabel: s.frameGap == 0
                      ? l10n.faceEveryFrame
                      : l10n.faceMilliseconds(s.frameGap),
                  onChanged: (v) =>
                      s.update(() => s.frameGap = (v / 10).round() * 10),
                ),
              ),
              SettingsNote(l10n.faceFrameGapNote),
              SettingsBlock(
                title: l10n.faceProcessing,
                child: ChoiceChips<FaceProcessing>(
                  options: FaceProcessing.values,
                  selected: s.processing,
                  label: (p) => p.label(l10n),
                  onSelect: (p) => s.update(() => s.processing = p),
                ),
              ),
              SettingsNote(l10n.faceProcessingNote),
              const SizedBox(height: 16),
              SettingsGroup(
                title: l10n.faceExternalGroup,
                rows: [
                  SettingsRow(
                    icon: TablerIcons.usb,
                    label: l10n.faceExternalCamera,
                    toggle: s.externalCamera,
                    onToggle: () =>
                        s.update(() => s.externalCamera = !s.externalCamera),
                  ),
                ],
                note: l10n.faceExternalNote,
              ),
              SettingsNote(l10n.facePrivacyNote),
            ],
          ),
        ),
      ),
    );
  }
}
