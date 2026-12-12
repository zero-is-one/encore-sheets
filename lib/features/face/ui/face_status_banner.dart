import 'package:flutter_tabler_icons/flutter_tabler_icons.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/app_settings.dart';
import '../../../core/l10n/l10n.dart';
import '../../../core/theme/encore_colors.dart';
import '../../../core/theme/encore_theme.dart';
import '../../../core/widgets/encore_widgets.dart';
import '../face_source.dart';
import '../face_turner.dart';

/// The band across the top of the Face gestures panel while face gestures
/// are off or can't run, saying why and what to do. Once they're on and
/// working there's none.
class FaceStatusBanner extends StatelessWidget {
  const FaceStatusBanner({
    required this.icon,
    required this.title,
    required this.text,
    this.color,
    this.button,
    super.key,
  });

  /// The banner [turner] needs now, or null when none is.
  static FaceStatusBanner? forTurner(BuildContext context, FaceTurner turner) {
    final l10n = context.l10n;
    if (!turner.supported) {
      return FaceStatusBanner(
        icon: TablerIcons.device_tablet,
        title: l10n.faceNeedsTabletTitle,
        text: l10n.faceNeedsTablet,
      );
    }
    final on = turner.settings.on;
    switch (turner.error) {
      case FaceSourceError.denied when !on:
        return FaceStatusBanner(
          icon: TablerIcons.camera_off,
          color: EncoreColors.rose,
          title: l10n.faceCameraDeniedTitle,
          text: l10n.faceCameraDenied,
          button: SoftButton(
            label: l10n.faceOpenSystemSettings,
            icon: TablerIcons.external_link,
            height: 40,
            radius: 12,
            onTap: openAppSettings,
          ),
        );
      case FaceSourceError.noCamera when !on:
        return FaceStatusBanner(
          icon: TablerIcons.camera_off,
          color: EncoreColors.rose,
          title: l10n.faceNoCameraTitle,
          text: l10n.faceNoCamera,
        );
      case FaceSourceError.failed when on:
        return FaceStatusBanner(
          icon: TablerIcons.alert_triangle,
          color: EncoreColors.rose,
          title: l10n.faceCameraFailedTitle,
          text: l10n.faceCameraFailed,
          button: SoftButton(
            label: l10n.faceTryAgain,
            icon: TablerIcons.refresh,
            height: 40,
            radius: 12,
            onTap: () {
              turner.disable();
              turner.enable();
            },
          ),
        );
      case _:
    }
    if (on) return null;
    return FaceStatusBanner(
      icon: TablerIcons.camera_off,
      title: l10n.faceOffTitle,
      text: l10n.faceOffText,
      button: AmberButton(
        label: l10n.faceTurnOn,
        icon: TablerIcons.power,
        height: 44,
        radius: 12,
        onTap: turner.enable,
      ),
    );
  }

  final IconData icon;
  final String title;
  final String text;

  /// Tint for a problem; a neutral band when null.
  final Color? color;
  final Widget? button;

  @override
  Widget build(BuildContext context) {
    final tint = color;
    return Container(
      margin: const EdgeInsets.fromLTRB(18, 2, 18, 8),
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: tint?.withValues(alpha: 0.1) ?? EncoreColors.fill,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(
          color: tint?.withValues(alpha: 0.35) ?? EncoreColors.border,
        ),
      ),
      child: Wrap(
        crossAxisAlignment: WrapCrossAlignment.center,
        spacing: 14,
        runSpacing: 10,
        children: [
          ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 560),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              spacing: 12,
              children: [
                AppIcon(
                  icon,
                  size: 24,
                  color: tint ?? EncoreColors.textSecondary,
                ),
                Flexible(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    spacing: 2,
                    children: [
                      Text(
                        title,
                        style: EncoreText.sans(
                          size: TextSize.subhead,
                          weight: FontWeight.w600,
                        ),
                      ),
                      Text(
                        text,
                        style: EncoreText.sans(
                          size: TextSize.callout,
                          color: EncoreColors.textTertiary,
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
          ?button,
        ],
      ),
    );
  }
}
