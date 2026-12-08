import 'package:flutter_tabler_icons/flutter_tabler_icons.dart';
import 'package:intl/intl.dart';
import 'package:material_ui/material_ui.dart';

import '../../../../core/l10n/l10n.dart';
import '../../../../core/theme/encore_colors.dart';
import '../../../../core/theme/encore_theme.dart';
import '../../../../core/widgets/encore_widgets.dart';
import '../../annotation/annotation_session.dart';
import '../../annotation/drawing_presets.dart';
import '../../annotation/rail/pen_rack.dart';
import '../../annotation/rail/tool_settings.dart';
import '../prefs_store.dart';
import '../settings_rows.dart';
import 'settings_controls.dart';

/// Settings › Annotation › Annotation tools: whether Select picks up what
/// was just placed, the saved pens on the markup bar (remove one, or bring
/// back the starting set) and the layers new ink can go on.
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
    final l10n = context.l10n;
    final width = NumberFormat('0.0', l10n.localeName);
    final pens = AnnotationSession.presets;
    final layers = AnnotationSession.layers;
    final tools = ToolSettings.shared;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        SettingsGroup(
          title: l10n.settingsGroupPlacing,
          rows: [
            SettingsRow(
              icon: TablerIcons.pointer,
              label: l10n.settingsSelectAfterCreate,
              toggle: tools.selectAfterCreate,
              onToggle: () => _change(
                () => tools.set(
                  () => tools.selectAfterCreate = !tools.selectAfterCreate,
                ),
              ),
            ),
          ],
        ),
        SettingsGroup(
          title: l10n.settingsGroupSavedPens,
          rows: [
            for (final (i, p) in pens.indexed)
              SizedBox(
                height: 46,
                child: Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 14),
                  child: Row(
                    spacing: 12,
                    children: [
                      PenSilhouette(pen: p),
                      Expanded(
                        child: Text(p.name, style: EncoreText.sans(size: 14)),
                      ),
                      Text(
                        l10n.settingsPenWidth(width.format(p.width)),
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
                            : () =>
                                  _change(() => AnnotationSession.removePen(i)),
                      ),
                    ],
                  ),
                ),
              ),
          ],
        ),
        SettingsGroup(
          title: l10n.settingsGroupLayers,
          rows: [
            for (final (i, l) in layers.indexed)
              SettingsRow(
                icon: AnnotationSession.activeLayer == i
                    ? TablerIcons.circle_check
                    : TablerIcons.stack_2,
                label: l.name,
                value: AnnotationSession.activeLayer == i
                    ? l10n.settingsLayerNewInk
                    : null,
                onTap: () => _change(() => AnnotationSession.activeLayer = i),
              ),
          ],
        ),
        const SizedBox(height: 12),
        SoftButton(
          icon: TablerIcons.refresh,
          label: l10n.settingsRestorePens,
          height: 40,
          radius: 12,
          onTap: () => _change(() {
            pens
              ..clear()
              ..addAll(startingPresets());
            ToolSettings.shared.set(() => ToolSettings.shared.pen = 0);
          }),
        ),
        SettingsNote(l10n.settingsAnnotationToolsNote),
      ],
    );
  }
}
