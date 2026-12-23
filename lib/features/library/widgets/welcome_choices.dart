import 'package:flutter_tabler_icons/flutter_tabler_icons.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/l10n/l10n.dart';
import '../../../core/l10n/no_runt.dart';
import '../../../core/theme/encore_colors.dart';
import '../../../core/theme/encore_theme.dart';
import '../../../core/widgets/encore_widgets.dart';
import '../../backup/backup_labels.dart';
import '../../backup/places/backup_folder.dart';
import '../../trash/trash.dart';

/// First launch: "How would you like to begin?", with two boxes, side by
/// side where there's room and one above the other where there isn't. Under
/// them is the way to the Trash, while there's something in it.
class WelcomeChoices extends StatelessWidget {
  const WelcomeChoices({
    required this.onNew,
    required this.onRestore,
    required this.onTrash,
    this.found,
    super.key,
  });

  final VoidCallback onNew;
  final VoidCallback onRestore;
  final VoidCallback onTrash;

  /// The newest backup in the device's own iCloud, which needs no sign-in
  /// to look in: the second box offers it by name.
  final BackupCopy? found;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final boxes = [
      _Choice(
        icon: TablerIcons.music_plus,
        title: l10n.welcomeNew,
        body: l10n.welcomeNewBody,
        onTap: onNew,
      ),
      _Choice(
        icon: TablerIcons.cloud_download,
        title: switch (found) {
          final b? => l10n.welcomeRestoreFound(l10n.commonScoreCount(b.scores)),
          null => l10n.welcomeRestore,
        },
        body: switch (found) {
          final b? => l10n.welcomeRestoreFoundBody(
            b.deviceName,
            backupTime(l10n, b.made),
          ),
          null => l10n.welcomeRestoreBody,
        },
        onTap: onRestore,
      ),
    ];
    return SafeArea(
      child: Center(
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(24),
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 720),
            child: LayoutBuilder(
              builder: (context, box) => Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Semantics(
                    header: true,
                    child: Text(
                      noRunt(
                        found == null ? l10n.welcomeTitle : l10n.welcomeBack,
                      ),
                      textAlign: TextAlign.center,
                      style: EncoreText.serif(
                        size: TextSize.display,
                        height: 1.2,
                        color: Colors.white,
                      ),
                    ),
                  ),
                  const SizedBox(height: 10),
                  Text(
                    l10n.welcomeBody,
                    textAlign: TextAlign.center,
                    style: EncoreText.sans(
                      size: TextSize.subhead,
                      color: EncoreColors.textSecondary,
                    ),
                  ),
                  const SizedBox(height: 32),
                  if (box.maxWidth >= 560)
                    IntrinsicHeight(
                      child: Row(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        spacing: 16,
                        children: [for (final b in boxes) Expanded(child: b)],
                      ),
                    )
                  else
                    Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      spacing: 12,
                      children: boxes,
                    ),
                  ListenableBuilder(
                    listenable: Trash.shared,
                    builder: (context, _) => Trash.shared.entries.isEmpty
                        ? const SizedBox.shrink()
                        : Padding(
                            padding: const EdgeInsets.only(top: 20),
                            child: Center(
                              child: SoftButton(
                                label: l10n.trashOpen,
                                icon: TablerIcons.trash,
                                onTap: onTrash,
                              ),
                            ),
                          ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _Choice extends StatelessWidget {
  const _Choice({
    required this.icon,
    required this.title,
    required this.body,
    required this.onTap,
  });

  final IconData icon;
  final String title;
  final String body;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => Tap(
    onTap: onTap,
    radius: 20,
    color: EncoreColors.fill,
    border: Border.all(color: EncoreColors.border),
    child: Padding(
      padding: const EdgeInsets.all(24),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          AppIcon(icon, size: 28, color: EncoreColors.amber),
          const SizedBox(height: 18),
          Text(
            title,
            style: EncoreText.sans(
              size: TextSize.title,
              weight: FontWeight.w600,
              color: Colors.white,
            ),
          ),
          const SizedBox(height: 6),
          Text(
            noRunt(body),
            style: EncoreText.sans(
              size: TextSize.body,
              height: 1.45,
              color: EncoreColors.textSecondary,
            ),
          ),
        ],
      ),
    ),
  );
}
