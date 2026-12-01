import 'package:flutter_tabler_icons/flutter_tabler_icons.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/l10n/l10n.dart';
import '../../../core/theme/encore_colors.dart';
import '../../../core/theme/encore_theme.dart';
import '../../../core/widgets/encore_widgets.dart';
import '../sync_settings.dart';
import 'sync_field.dart';

/// WebDAV folder: server, folder, user name and password (kept in secure
/// storage), and Test connection.
class WebDavDetails extends StatelessWidget {
  const WebDavDetails({
    required this.settings,
    required this.onTest,
    super.key,
  });

  final SyncSettings settings;
  final VoidCallback onTest;

  @override
  Widget build(BuildContext context) {
    final s = settings;
    final l10n = context.l10n;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      spacing: 8,
      children: [
        SyncField(
          label: l10n.syncFieldServer,
          hint: 'https://cloud.example.com/dav',
          keyboard: TextInputType.url,
          value: s.server,
          onChanged: (v) => s.update(() => s.server = v),
        ),
        SyncField(
          label: l10n.syncFieldFolder,
          hint: '/Encore Sheets',
          value: s.folder,
          onChanged: (v) => s.update(() => s.folder = v),
        ),
        SyncField(
          label: l10n.syncFieldUser,
          hint: l10n.syncOptional,
          value: s.user,
          onChanged: (v) => s.update(() => s.user = v),
        ),
        SyncField(
          label: l10n.syncFieldPassword,
          hint: l10n.syncPasswordHint,
          value: s.password,
          obscure: true,
          onChanged: (v) => s.update(() => s.password = v),
        ),
        Align(
          alignment: AlignmentDirectional.centerStart,
          child: SoftButton(
            label: l10n.syncTestConnection,
            icon: TablerIcons.server,
            height: 36,
            radius: 10,
            fontSize: 13,
            horizontal: 12,
            onTap: onTest,
          ),
        ),
      ],
    );
  }
}

/// iCloud Drive: not built yet (it needs an iCloud container in the
/// Apple app).
class ICloudDetails extends StatelessWidget {
  const ICloudDetails({super.key});

  @override
  Widget build(BuildContext context) => SyncNote(context.l10n.syncICloudNote);
}

/// A short note with an info icon.
class SyncNote extends StatelessWidget {
  const SyncNote(this.text, {super.key});

  final String text;

  @override
  Widget build(BuildContext context) => Row(
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [
      AppIcon(
        TablerIcons.info_circle,
        size: 13,
        color: EncoreColors.white(0.5),
      ),
      const SizedBox(width: 8),
      Expanded(
        child: Text(
          text,
          style: EncoreText.sans(size: 12, color: EncoreColors.white(0.55)),
        ),
      ),
    ],
  );
}
