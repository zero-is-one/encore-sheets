import 'package:flutter_tabler_icons/flutter_tabler_icons.dart';
import 'package:material_ui/material_ui.dart';

import '../../../../core/l10n/l10n.dart';
import '../../../../core/widgets/encore_widgets.dart';
import '../../../face/face_live_preview.dart';
import '../../../face/face_source.dart';
import '../../../face/face_turner.dart';
import '../../widgets/reader_dialogs.dart';
import '../app_prefs.dart';
import '../settings_rows.dart';
import 'settings_controls.dart';

/// Tools › Face gestures: a live camera readout, the
/// gesture mode, threshold, reverse, and Start (which asks for camera
/// access). While on, the reader shows a green camera dot by the page pill
/// and turns pages on gestures (`FaceTurner`).
class FaceGesturesPage extends StatefulWidget {
  const FaceGesturesPage({super.key});

  @override
  State<FaceGesturesPage> createState() => _FaceGesturesPageState();
}

class _FaceGesturesPageState extends State<FaceGesturesPage> {
  // Kept so the same turner is detached even if `shared` is swapped.
  final _turner = FaceTurner.shared;

  @override
  void initState() {
    super.initState();
    // The camera runs while this page is open, for the live readout.
    _turner.attach();
  }

  @override
  void dispose() {
    _turner.detach();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final t = _turner;
    final f = t.prefs;
    return ListenableBuilder(
      listenable: Listenable.merge([f, t]),
      builder: (context, _) => Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          const SizedBox(height: 16),
          FaceLivePreview(turner: t),
          SettingsBlock(
            title: l10n.settingsFaceGroupGesture,
            child: ChoiceChips<FaceMode>(
              options: FaceMode.values,
              selected: f.mode,
              label: (m) => m.label(l10n),
              onSelect: (m) => f.update(() => f.mode = m),
            ),
          ),
          SettingsGroup(
            title: l10n.settingsFaceGroupTuning,
            rows: [
              SettingsSlider(
                label: l10n.settingsFaceThreshold,
                value: f.threshold,
                valueLabel: f.threshold < 0.34
                    ? l10n.settingsFaceThresholdSensitive
                    : f.threshold < 0.67
                    ? l10n.settingsFaceThresholdNormal
                    : l10n.settingsFaceThresholdDeliberate,
                onChanged: (v) => f.update(() => f.threshold = v),
              ),
              SettingsRow(
                icon: TablerIcons.arrows_exchange,
                label: l10n.settingsFaceReverse,
                toggle: f.reverse,
                onToggle: () => f.update(() => f.reverse = !f.reverse),
              ),
            ],
          ),
          const SizedBox(height: 16),
          if (!t.supported)
            SettingsNote(l10n.settingsFaceNeedsTablet)
          else ...[
            if (f.on)
              SoftButton(
                label: l10n.settingsFaceStop,
                icon: TablerIcons.player_stop,
                height: 44,
                radius: 12,
                onTap: t.disable,
              )
            else
              AmberButton(
                label: l10n.settingsFaceStart,
                icon: TablerIcons.camera,
                height: 44,
                radius: 12,
                expand: true,
                onTap: t.enable,
              ),
            if (_problem(l10n, t.error) case final p?) SettingsNote(p),
            SettingsNote(l10n.settingsFacePrivacyNote),
          ],
        ],
      ),
    );
  }

  static String? _problem(AppLocalizations l10n, FaceSourceError? e) =>
      switch (e) {
        null => null,
        FaceSourceError.denied => l10n.settingsFaceErrorDenied,
        FaceSourceError.noCamera => l10n.settingsFaceErrorNoCamera,
        FaceSourceError.failed => l10n.settingsFaceErrorFailed,
      };
}

/// Tools › Face gestures: [FaceGesturesPage] in its own panel.
class FaceGesturesCard extends StatelessWidget {
  const FaceGesturesCard({required this.onClose, super.key});

  final VoidCallback onClose;

  @override
  Widget build(BuildContext context) => ReaderDialog(
    title: context.l10n.settingsFaceGestures,
    width: 520,
    onClose: onClose,
    children: const [FaceGesturesPage(), SizedBox(height: 8)],
  );
}
