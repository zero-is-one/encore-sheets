import 'package:flutter_tabler_icons/flutter_tabler_icons.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/l10n/l10n.dart';
import '../../../core/theme/encore_colors.dart';
import '../../../core/theme/encore_theme.dart';
import '../../../core/widgets/encore_widgets.dart';
import '../templates.dart';

/// Where a new score comes from.
enum ImportSource { files, scan, catalog, cloud }

/// Dropdown beside the Scores popover's Import button: every way to add
/// scores. Templates opens a list of blank templates in place.
class ImportMenu extends StatefulWidget {
  const ImportMenu({
    required this.onSource,
    required this.onTemplate,
    super.key,
  });

  final ValueChanged<ImportSource> onSource;
  final ValueChanged<ScoreTemplate> onTemplate;

  @override
  State<ImportMenu> createState() => _ImportMenuState();
}

class _ImportMenuState extends State<ImportMenu> {
  bool _templates = false;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final items = [
      (
        ImportSource.files,
        TablerIcons.file_type_pdf,
        l10n.importFromFilesTitle,
        l10n.importFromFilesDetail,
      ),
      (
        ImportSource.scan,
        TablerIcons.camera_filled,
        l10n.importScanTitle,
        l10n.importScanDetail,
      ),
      (
        ImportSource.catalog,
        TablerIcons.building_bank,
        l10n.importCatalogTitle,
        l10n.importCatalogDetail,
      ),
      (
        ImportSource.cloud,
        TablerIcons.cloud_download,
        l10n.importCloudTitle,
        l10n.importCloudDetail,
      ),
    ];
    return FrostedPanel(
      width: 260,
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: _templates
            ? [
                _row(
                  TablerIcons.chevron_left,
                  l10n.importTemplatesTitle,
                  l10n.importTemplatesPick,
                  () => setState(() => _templates = false),
                  directionalIcon: true,
                ),
                for (final t in ScoreTemplate.values)
                  _row(
                    TablerIcons.file_music,
                    t.label(l10n),
                    t.detail(l10n),
                    () => widget.onTemplate(t),
                  ),
              ]
            : [
                for (final (source, icon, title, sub) in items)
                  _row(icon, title, sub, () => widget.onSource(source)),
                _row(
                  TablerIcons.file_text,
                  l10n.importTemplatesTitle,
                  l10n.importTemplatesDetail,
                  () => setState(() => _templates = true),
                ),
              ],
      ),
    );
  }

  Widget _row(
    IconData icon,
    String title,
    String sub,
    VoidCallback onTap, {
    bool directionalIcon = false,
  }) => Tap(
    onTap: onTap,
    child: Padding(
      padding: const EdgeInsets.all(10),
      child: Row(
        children: [
          Container(
            width: 36,
            height: 36,
            decoration: BoxDecoration(
              color: EncoreColors.white(0.08),
              borderRadius: BorderRadius.circular(8),
            ),
            child: Center(
              child: AppIcon(
                icon,
                size: 14,
                color: Colors.white,
                directional: directionalIcon,
              ),
            ),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  title,
                  style: EncoreText.sans(size: 13, weight: FontWeight.w500),
                ),
                Text(
                  sub,
                  style: EncoreText.sans(
                    size: 11,
                    color: EncoreColors.white(0.45),
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    ),
  );
}
