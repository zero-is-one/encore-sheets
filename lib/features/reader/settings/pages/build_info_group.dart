import 'package:flutter/services.dart';
import 'package:flutter_tabler_icons/flutter_tabler_icons.dart';
import 'package:material_ui/material_ui.dart';

import '../../../../core/build_info/build_info.dart';
import '../../../../core/l10n/l10n.dart';
import '../../../../core/widgets/app_toast.dart';
import '../../widgets/support_card.dart';
import '../settings_rows.dart';

/// Advanced options › This build: the app version and, for builds made by
/// `tool/tablet.ps1`, the commit and branch they run ([buildInfo]), with
/// Copy for the full details.
class BuildInfoGroup extends StatelessWidget {
  const BuildInfoGroup({super.key});

  /// The text Copy puts on the clipboard.
  static String details(BuildInfo info) => [
    'Encore Sheets ${SupportCard.version}',
    if (info.known) info.describe(),
  ].join('\n');

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    return ValueListenableBuilder(
      valueListenable: buildInfo,
      builder: (context, info, _) => SettingsGroup(
        title: l10n.settingsGroupBuild,
        rows: [
          SettingsRow(
            icon: TablerIcons.info_circle,
            label: l10n.settingsBuildVersion,
            value: SupportCard.version,
          ),
          if (info.known) ...[
            SettingsRow(
              icon: TablerIcons.git_commit,
              label: l10n.settingsBuildCommit,
              value: info.commitLabel,
            ),
            if (info.branch.isNotEmpty)
              SettingsRow(
                icon: TablerIcons.git_branch,
                label: l10n.settingsBuildBranch,
                value: info.branch,
              ),
          ],
          SettingsRow(
            icon: TablerIcons.copy,
            label: l10n.settingsBuildDetails,
            action: l10n.commonCopy,
            onTap: () async {
              await Clipboard.setData(ClipboardData(text: details(info)));
              if (context.mounted) {
                showAppToast(context, l10n.settingsBuildCopied);
              }
            },
          ),
        ],
      ),
    );
  }
}
