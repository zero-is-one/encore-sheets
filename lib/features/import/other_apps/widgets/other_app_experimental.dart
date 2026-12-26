import 'package:material_ui/material_ui.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../../../core/l10n/l10n.dart';
import '../../../../core/theme/encore_colors.dart';
import '../../../../core/theme/encore_theme.dart';
import '../../../../core/widgets/encore_widgets.dart';
import '../other_app.dart';

/// Before importing [app]'s backup: if its import is experimental, warns
/// so and asks for example backups on its GitHub issue. True to go on
/// (always, for an app whose import isn't experimental).
Future<bool> confirmExperimentalImport(
  BuildContext context,
  OtherApp app,
) async {
  final issue = app.experimentalIssue;
  if (issue == null) return true;
  final go = await showDialog<bool>(
    context: context,
    barrierColor: EncoreColors.scrim,
    builder: (context) => Dialog(
      backgroundColor: Colors.transparent,
      elevation: 0,
      insetPadding: const EdgeInsets.all(24),
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 420),
        child: FrostedPanel(
          padding: const EdgeInsets.all(16),
          child: _Warning(app: app, issue: issue),
        ),
      ),
    ),
  );
  return go ?? false;
}

class _Warning extends StatelessWidget {
  const _Warning({required this.app, required this.issue});

  final OtherApp app;
  final Uri issue;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final name = app.label(l10n);
    void close(bool go) => Navigator.of(context).pop(go);
    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      spacing: 12,
      children: [
        Row(
          spacing: 10,
          children: [
            const Icon(
              Icons.science_outlined,
              size: 20,
              color: EncoreColors.attention,
            ),
            Expanded(
              child: Text(
                l10n.importOtherExperimentalTitle(name),
                style: EncoreText.sans(
                  size: TextSize.subhead,
                  weight: FontWeight.w600,
                ),
              ),
            ),
          ],
        ),
        Text(
          l10n.importOtherExperimentalBody(name),
          style: EncoreText.sans(
            size: TextSize.callout,
            color: EncoreColors.textSecondary,
          ),
        ),
        Align(
          alignment: AlignmentDirectional.centerStart,
          child: SoftButton(
            label: l10n.importOtherExperimentalShare,
            height: 34,
            radius: 10,
            fontSize: 12.5,
            horizontal: 12,
            onTap: () => launchUrl(issue, mode: LaunchMode.externalApplication),
          ),
        ),
        Wrap(
          alignment: WrapAlignment.end,
          spacing: 8,
          runSpacing: 8,
          children: [
            SoftButton(
              label: l10n.commonCancel,
              height: 38,
              radius: 10,
              fontSize: 13,
              horizontal: 14,
              onTap: () => close(false),
            ),
            AmberButton(
              label: l10n.importOtherExperimentalContinue,
              height: 38,
              radius: 10,
              fontSize: 13,
              horizontal: 16,
              onTap: () => close(true),
            ),
          ],
        ),
      ],
    );
  }
}
