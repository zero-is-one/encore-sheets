import 'package:flutter_tabler_icons/flutter_tabler_icons.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/theme/encore_colors.dart';
import '../../../core/theme/encore_theme.dart';
import '../../../core/widgets/encore_widgets.dart';

/// How backups stand when there's nothing to do about it: one small line.
class BackupMenuLine extends StatelessWidget {
  const BackupMenuLine({
    required this.icon,
    required this.color,
    required this.text,
    this.onTap,
    super.key,
  });

  final IconData icon;

  /// The icon's color.
  final Color color;
  final String text;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) => ConstrainedBox(
    constraints: const BoxConstraints(minHeight: 44),
    child: Tap(
      onTap: onTap,
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
        child: Row(
          children: [
            SizedBox(
              width: 16,
              child: Center(child: AppIcon(icon, size: 14, color: color)),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Text(
                text,
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
                style: EncoreText.sans(
                  size: TextSize.footnote,
                  color: EncoreColors.textTertiary,
                ),
              ),
            ),
          ],
        ),
      ),
    ),
  );
}

/// A backup problem only the user can solve: what's wrong, and the button
/// that helps. Red when nothing outside this device is as it should be
/// ([alert]), else orange. On [oneLine] the button is beside the title and
/// there's no detail.
class BackupMenuCard extends StatelessWidget {
  const BackupMenuCard({
    required this.title,
    required this.detail,
    required this.action,
    required this.onAction,
    this.icon = TablerIcons.alert_circle,
    this.alert = false,
    this.onTap,
    this.oneLine = false,
    super.key,
  });

  final IconData icon;
  final String title;
  final String detail;

  /// The button's label.
  final String action;
  final VoidCallback? onAction;
  final bool alert;

  /// Tapping the words.
  final VoidCallback? onTap;

  final bool oneLine;

  static const _alertText = EncoreColors.alertText;

  @override
  Widget build(BuildContext context) {
    final tint = alert ? EncoreColors.rose : EncoreColors.attention;
    if (oneLine) return _line(tint);
    return Material(
      color: tint.withValues(alpha: 0.1),
      borderRadius: BorderRadius.circular(12),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Tap(
            onTap: onTap,
            child: Padding(
              padding: const EdgeInsets.fromLTRB(12, 10, 12, 8),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Padding(
                    padding: const EdgeInsets.only(top: 2),
                    child: SizedBox(
                      width: 16,
                      child: Center(
                        child: AppIcon(icon, size: 14, color: tint),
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
                          maxLines: 2,
                          overflow: TextOverflow.ellipsis,
                          style: EncoreText.sans(
                            size: TextSize.callout,
                            weight: FontWeight.w500,
                            color: alert
                                ? _alertText
                                : EncoreColors.textPrimary,
                          ),
                        ),
                        Text(
                          detail,
                          maxLines: 2,
                          overflow: TextOverflow.ellipsis,
                          style: EncoreText.sans(
                            size: TextSize.footnote,
                            color: alert
                                ? _alertText
                                : EncoreColors.textSecondary,
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(12, 0, 12, 12),
            child: ConstrainedBox(
              constraints: const BoxConstraints(minHeight: 44),
              child: Tap(
                onTap: onAction,
                radius: 10,
                color: EncoreColors.fillActive,
                child: Center(
                  heightFactor: 1,
                  child: Padding(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 12,
                      vertical: 8,
                    ),
                    child: Text(
                      action,
                      textAlign: TextAlign.center,
                      style: EncoreText.sans(
                        size: TextSize.callout,
                        weight: FontWeight.w500,
                        color: Colors.white,
                      ),
                    ),
                  ),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _line(Color tint) => Material(
    color: tint.withValues(alpha: 0.1),
    borderRadius: BorderRadius.circular(12),
    child: SizedBox(
      height: 44,
      child: Row(
        children: [
          Expanded(
            child: Tap(
              onTap: onTap,
              child: Padding(
                padding: const EdgeInsetsDirectional.only(start: 12, end: 8),
                child: Row(
                  children: [
                    AppIcon(icon, size: 14, color: tint),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Text(
                        title,
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                        style: EncoreText.sans(
                          size: TextSize.footnote,
                          weight: FontWeight.w500,
                          color: alert ? _alertText : EncoreColors.textPrimary,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
          ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 240),
            child: Tap(
              onTap: onAction,
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: 12),
                child: Center(
                  widthFactor: 1,
                  child: Text(
                    action,
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: EncoreText.sans(
                      size: TextSize.footnote,
                      weight: FontWeight.w600,
                      color: EncoreColors.amber,
                    ),
                  ),
                ),
              ),
            ),
          ),
        ],
      ),
    ),
  );
}
