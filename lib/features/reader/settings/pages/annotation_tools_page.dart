import 'package:flutter_tabler_icons/flutter_tabler_icons.dart';
import 'package:material_ui/material_ui.dart';

import '../../../../core/theme/encore_colors.dart';
import '../../../../core/theme/encore_theme.dart';
import '../../../../core/widgets/encore_widgets.dart';
import '../../annotation/annotation_session.dart';
import '../../annotation/drawing_presets.dart';
import '../prefs_store.dart';
import '../settings_rows.dart';
import 'settings_controls.dart';

/// Settings › Annotation › Annotation tools: the saved pens on the
/// markup bar (remove one, or bring back the starting set) and the layers
/// new ink can go on.
class AnnotationToolsPage extends StatefulWidget {
  const AnnotationToolsPage({super.key});

  @override
  State<AnnotationToolsPage> createState() => _AnnotationToolsPageState();
}

class _AnnotationToolsPageState extends State<AnnotationToolsPage> {
  void _change(VoidCallback change) {
    setState(change);
    PrefsStore.save();
  }

  @override
  Widget build(BuildContext context) {
    final pens = AnnotationSession.presets;
    final layers = AnnotationSession.layers;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        SettingsGroup(
          title: 'SAVED PENS',
          rows: [
            for (final (i, p) in pens.indexed)
              SizedBox(
                height: 46,
                child: Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 14),
                  child: Row(
                    spacing: 12,
                    children: [
                      SizedBox(
                        width: 26,
                        height: 26,
                        child: PresetSwatch(
                          preset: p,
                          selected: false,
                          onTap: () {},
                        ),
                      ),
                      Expanded(
                        child: Text(p.name, style: EncoreText.sans(size: 14)),
                      ),
                      Text(
                        '${p.width.toStringAsFixed(1)} pt',
                        style: EncoreText.sans(
                          size: 12,
                          color: EncoreColors.white(0.45),
                        ),
                      ),
                      RoundIconButton(
                        icon: TablerIcons.trash,
                        size: 30,
                        background: Colors.transparent,
                        onTap: pens.length <= 1
                            ? null
                            : () => _change(() => pens.removeAt(i)),
                      ),
                    ],
                  ),
                ),
              ),
          ],
        ),
        SettingsGroup(
          title: 'LAYERS',
          rows: [
            for (final (i, l) in layers.indexed)
              SettingsRow(
                icon: AnnotationSession.activeLayer == i
                    ? TablerIcons.circle_check
                    : TablerIcons.stack_2,
                label: l.name,
                value: AnnotationSession.activeLayer == i ? 'New ink' : null,
                onTap: () => _change(() => AnnotationSession.activeLayer = i),
              ),
          ],
        ),
        const SizedBox(height: 12),
        SoftButton(
          icon: TablerIcons.refresh,
          label: 'Restore the starting pens',
          height: 40,
          radius: 12,
          onTap: () => _change(
            () => pens
              ..clear()
              ..addAll(startingPresets()),
          ),
        ),
        const SettingsNote(
          'Add or edit pens from the markup bar: tap + beside the pens, or '
          'hold a pen to edit it. Layers are shown and hidden from the '
          'Layers button there.',
        ),
      ],
    );
  }
}
