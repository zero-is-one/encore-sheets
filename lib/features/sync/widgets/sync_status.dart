import 'package:flutter_tabler_icons/flutter_tabler_icons.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/l10n/l10n.dart';
import '../../../core/theme/encore_colors.dart';
import '../../../core/theme/encore_theme.dart';
import '../../../core/widgets/encore_widgets.dart';

/// "Synced · 2 min ago" with Sync now; a spinner while [syncing].
class SyncStatus extends StatelessWidget {
  const SyncStatus({
    required this.status,
    required this.method,
    required this.syncing,
    required this.onSyncNow,
    super.key,
  });

  final String status;
  final String method;
  final bool syncing;
  final VoidCallback onSyncNow;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    return Container(
      padding: const EdgeInsetsDirectional.fromSTEB(14, 12, 12, 12),
      decoration: BoxDecoration(
        color: EncoreColors.white(0.05),
        borderRadius: BorderRadius.circular(14),
      ),
      child: Row(
        children: [
          SizedBox.square(
            dimension: 18,
            child: syncing
                ? const CircularProgressIndicator(
                    strokeWidth: 2,
                    color: EncoreColors.amber,
                  )
                : const Center(
                    child: AppIcon(
                      TablerIcons.cloud_filled,
                      size: 14,
                      color: EncoreColors.emerald,
                    ),
                  ),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  syncing ? l10n.syncSyncing : status,
                  style: EncoreText.sans(size: 14, weight: FontWeight.w500),
                ),
                Text(
                  l10n.syncUsingMethod(method),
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
          const SizedBox(width: 8),
          Opacity(
            opacity: syncing ? 0.4 : 1,
            child: SoftButton(
              label: l10n.syncNow,
              icon: TablerIcons.refresh,
              height: 36,
              radius: 10,
              fontSize: 13,
              horizontal: 12,
              onTap: syncing ? () {} : onSyncNow,
            ),
          ),
        ],
      ),
    );
  }
}
