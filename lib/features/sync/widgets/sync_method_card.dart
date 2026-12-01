import 'package:flutter_tabler_icons/flutter_tabler_icons.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/l10n/l10n.dart';
import '../../../core/theme/encore_colors.dart';
import '../../../core/theme/encore_theme.dart';
import '../../../core/widgets/encore_widgets.dart';

/// One sync method (Nearby device, WebDAV folder, iCloud Drive). Tapping
/// makes it active; the active card has an amber edge and shows [details].
class SyncMethodCard extends StatelessWidget {
  const SyncMethodCard({
    required this.icon,
    required this.title,
    required this.description,
    required this.active,
    required this.onTap,
    required this.details,
    super.key,
  });

  final IconData icon;
  final String title;
  final String description;
  final bool active;
  final VoidCallback onTap;
  final Widget details;

  @override
  Widget build(BuildContext context) {
    return Container(
      decoration: BoxDecoration(
        color: active ? EncoreColors.white(0.07) : EncoreColors.white(0.04),
        borderRadius: BorderRadius.circular(14),
        border: Border.all(
          color: active ? EncoreColors.amber : EncoreColors.white(0.06),
          width: active ? 1.5 : 1,
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Tap(
            onTap: onTap,
            radius: 14,
            child: Padding(
              padding: const EdgeInsets.all(12),
              child: Row(
                children: [
                  Container(
                    width: 36,
                    height: 36,
                    decoration: BoxDecoration(
                      color: active
                          ? EncoreColors.amber.withValues(alpha: 0.15)
                          : EncoreColors.white(0.06),
                      borderRadius: BorderRadius.circular(10),
                    ),
                    child: Center(
                      child: AppIcon(
                        icon,
                        size: 15,
                        color: active
                            ? EncoreColors.amber
                            : EncoreColors.white(0.8),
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
                          style: EncoreText.sans(
                            size: 14,
                            weight: FontWeight.w500,
                          ),
                        ),
                        Text(
                          description,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: EncoreText.sans(
                            size: 12,
                            color: EncoreColors.white(0.5),
                          ),
                        ),
                      ],
                    ),
                  ),
                  if (active) _badge(context) else _radio(),
                ],
              ),
            ),
          ),
          if (active)
            Padding(
              padding: const EdgeInsets.fromLTRB(12, 0, 12, 12),
              child: details,
            ),
        ],
      ),
    );
  }

  Widget _badge(BuildContext context) => Container(
    padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
    decoration: BoxDecoration(
      color: EncoreColors.amber.withValues(alpha: 0.15),
      borderRadius: BorderRadius.circular(6),
    ),
    child: Text(
      context.l10n.syncActive,
      style: EncoreText.sans(
        size: 11,
        weight: FontWeight.w600,
        color: EncoreColors.amber,
      ),
    ),
  );

  Widget _radio() =>
      AppIcon(TablerIcons.circle, size: 16, color: EncoreColors.white(0.25));
}
