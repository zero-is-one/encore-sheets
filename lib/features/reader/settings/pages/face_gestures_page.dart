import 'package:flutter_tabler_icons/flutter_tabler_icons.dart';
import 'package:material_ui/material_ui.dart';

import '../../../../core/widgets/encore_widgets.dart';
import '../../../face/face_live_preview.dart';
import '../../../face/face_source.dart';
import '../../../face/face_turner.dart';
import '../app_prefs.dart';
import '../settings_rows.dart';
import 'settings_controls.dart';

/// Settings › Page turning › Face gestures: a live camera readout, the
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
            title: 'GESTURE',
            child: ChoiceChips<FaceMode>(
              options: FaceMode.values,
              selected: f.mode,
              label: (m) => m.label,
              onSelect: (m) => f.update(() => f.mode = m),
            ),
          ),
          SettingsGroup(
            title: 'TUNING',
            rows: [
              SettingsSlider(
                label: 'Threshold',
                value: f.threshold,
                valueLabel: f.threshold < 0.34
                    ? 'Sensitive'
                    : f.threshold < 0.67
                    ? 'Normal'
                    : 'Deliberate',
                onChanged: (v) => f.update(() => f.threshold = v),
              ),
              SettingsRow(
                icon: TablerIcons.arrows_exchange,
                label: 'Reverse directions',
                toggle: f.reverse,
                onToggle: () => f.update(() => f.reverse = !f.reverse),
              ),
            ],
          ),
          const SizedBox(height: 16),
          if (!t.supported)
            const SettingsNote(
              'Face gestures need a tablet: they work on Android tablets and '
              'iPads with a front camera.',
            )
          else ...[
            if (f.on)
              SoftButton(
                label: 'Stop face gestures',
                icon: TablerIcons.player_stop,
                height: 44,
                radius: 12,
                onTap: t.disable,
              )
            else
              AmberButton(
                label: 'Start face gestures',
                icon: TablerIcons.camera,
                height: 44,
                radius: 12,
                expand: true,
                onTap: t.enable,
              ),
            if (_problem(t.error) case final p?) SettingsNote(p),
            const SettingsNote(
              'Uses the front camera. Images stay on this device and are '
              'never saved. Watch the bar while you try a gesture: a page '
              'turns when it passes the line.',
            ),
          ],
        ],
      ),
    );
  }

  static String? _problem(FaceSourceError? e) => switch (e) {
    null => null,
    FaceSourceError.denied =>
      'Camera access is off. Allow it for Encore in system settings, then '
          'start again.',
    FaceSourceError.noCamera => 'This device has no front camera.',
    FaceSourceError.failed => 'The camera could not start. Try again.',
  };
}
