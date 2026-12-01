import 'package:flutter/services.dart';
import 'package:flutter_tabler_icons/flutter_tabler_icons.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/l10n/l10n.dart';
import '../../../core/theme/encore_colors.dart';
import '../../../core/theme/encore_theme.dart';
import '../../../core/widgets/encore_widgets.dart';
import '../nearby/nearby_sync.dart';
import '../sync_error.dart';
import 'method_details.dart';
import 'sync_field.dart';

/// Nearby device: show a code here, or type the code another device
/// shows and sync with it.
class NearbyDetails extends StatelessWidget {
  const NearbyDetails({required this.onHost, required this.onJoin, super.key});

  final VoidCallback onHost;
  final VoidCallback onJoin;

  @override
  Widget build(BuildContext context) {
    final n = NearbySync.shared;
    final l10n = context.l10n;
    return ListenableBuilder(
      listenable: n,
      builder: (context, _) => Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        spacing: 10,
        children: [
          if (n.code case final code?) ...[
            Text(
              l10n.syncNearbyCodeLabel,
              style: EncoreText.label(color: EncoreColors.white(0.45)),
            ),
            Text(
              '${code.substring(0, 3)} ${code.substring(3)}',
              style: EncoreText.sans(
                size: 30,
                weight: FontWeight.w600,
                color: EncoreColors.amber,
              ).copyWith(letterSpacing: 4),
            ),
          ] else ...[
            SyncNote(l10n.syncNearbyHowTo),
            Row(
              spacing: 8,
              children: [
                Expanded(
                  child: SyncField(
                    label: l10n.syncFieldCode,
                    hint: l10n.syncCodeHint,
                    keyboard: TextInputType.number,
                    formatters: [
                      FilteringTextInputFormatter.digitsOnly,
                      LengthLimitingTextInputFormatter(6),
                    ],
                    value: n.typedCode,
                    onChanged: (v) => n.typedCode = v,
                  ),
                ),
                _button(
                  l10n.syncJoinButton,
                  TablerIcons.refresh,
                  n.syncing ? null : onJoin,
                ),
              ],
            ),
          ],
          if (nearbyStatus(l10n, n) case final status?)
            Text(
              status,
              style: EncoreText.sans(
                size: 12.5,
                color: EncoreColors.white(0.6),
              ),
            ),
          Align(
            alignment: AlignmentDirectional.centerStart,
            child: n.hosting
                ? _button(l10n.syncStopShowing, TablerIcons.x, n.stop)
                : _button(
                    l10n.syncShowCode,
                    TablerIcons.devices,
                    n.syncing ? null : onHost,
                  ),
          ),
        ],
      ),
    );
  }

  Widget _button(String label, IconData icon, VoidCallback? onTap) => Opacity(
    opacity: onTap == null ? 0.4 : 1,
    child: SoftButton(
      label: label,
      icon: icon,
      height: 36,
      radius: 10,
      fontSize: 13,
      horizontal: 12,
      onTap: onTap ?? () {},
    ),
  );
}

/// The status line of [n] ("Synced with Studio iPad"); null when idle.
String? nearbyStatus(AppLocalizations l10n, NearbySync n) {
  final peer = n.peer ?? l10n.syncNearbyOtherDevice;
  return switch (n.phase) {
    NearbyPhase.idle => null,
    NearbyPhase.showingCode => l10n.syncNearbyShowing,
    NearbyPhase.looking => l10n.syncNearbyLooking,
    NearbyPhase.syncing => l10n.syncNearbySyncingWith(peer),
    NearbyPhase.synced => switch (n.hostedReport) {
      final r? => l10n.syncNearbySyncedWithReport(peer, r.summary(l10n)),
      null => l10n.syncNearbySyncedWith(peer),
    },
    NearbyPhase.failed => l10n.syncFailed(
      syncErrorText(l10n, n.failure ?? ''),
    ),
  };
}
