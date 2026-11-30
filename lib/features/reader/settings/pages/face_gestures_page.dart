import 'package:flutter_tabler_icons/flutter_tabler_icons.dart';
import 'package:material_ui/material_ui.dart';

import '../../../../core/theme/encore_colors.dart';
import '../../../../core/theme/encore_theme.dart';
import '../../../../core/widgets/encore_widgets.dart';
import '../app_prefs.dart';
import '../settings_rows.dart';
import 'settings_controls.dart';

/// Settings › Page turning › Face gestures: a camera preview, the gesture
/// mode, threshold, reverse, and Start. While on, the reader shows a green
/// camera dot by the page pill. UI only: there's no camera yet.
class FaceGesturesPage extends StatelessWidget {
  const FaceGesturesPage({super.key});

  @override
  Widget build(BuildContext context) {
    final f = FaceTurns.shared;
    return ListenableBuilder(
      listenable: f,
      builder: (context, _) => Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          const SizedBox(height: 16),
          _Preview(on: f.on, mode: f.mode),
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
          f.on
              ? SoftButton(
                  label: 'Stop face gestures',
                  icon: TablerIcons.player_stop,
                  height: 44,
                  radius: 12,
                  onTap: () => f.update(() => f.on = false),
                )
              : AmberButton(
                  label: 'Start face gestures',
                  icon: TablerIcons.camera,
                  height: 44,
                  radius: 12,
                  expand: true,
                  onTap: () => f.update(() => f.on = true),
                ),
          const SettingsNote(
            'Uses the front camera. Images stay on this device and are never '
            'saved.',
          ),
        ],
      ),
    );
  }
}

/// Dark camera preview with a face outline and what the gesture does.
class _Preview extends StatelessWidget {
  const _Preview({required this.on, required this.mode});

  final bool on;
  final FaceMode mode;

  @override
  Widget build(BuildContext context) {
    final hint = switch (mode) {
      FaceMode.head => 'Turn your head right for next, left for previous',
      FaceMode.wink => 'Wink right eye for next, left eye for previous',
      FaceMode.mouth => 'Open your mouth for next page',
    };
    return Container(
      height: 150,
      decoration: BoxDecoration(
        color: Colors.black,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(
          color: on ? EncoreColors.emerald : EncoreColors.white(0.1),
        ),
      ),
      child: Stack(
        children: [
          Center(
            child: AppIcon(
              TablerIcons.face_id,
              size: 64,
              color: on ? EncoreColors.emerald : EncoreColors.white(0.25),
            ),
          ),
          Positioned(
            left: 12,
            top: 10,
            child: Text(
              on ? '● Watching' : 'Camera off',
              style: EncoreText.sans(
                size: 11.5,
                weight: FontWeight.w600,
                color: on ? EncoreColors.emerald : EncoreColors.white(0.4),
              ),
            ),
          ),
          Positioned(
            left: 12,
            right: 12,
            bottom: 10,
            child: Text(
              hint,
              textAlign: TextAlign.center,
              style: EncoreText.sans(size: 12, color: EncoreColors.white(0.7)),
            ),
          ),
        ],
      ),
    );
  }
}
