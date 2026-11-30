import 'package:flutter/services.dart';
import 'package:flutter_tabler_icons/flutter_tabler_icons.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/theme/encore_colors.dart';
import '../../../core/theme/encore_theme.dart';
import '../../../core/widgets/encore_widgets.dart';
import '../nearby/nearby_sync.dart';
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
    return ListenableBuilder(
      listenable: n,
      builder: (context, _) => Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        spacing: 10,
        children: [
          if (n.code case final code?) ...[
            Text(
              'CODE',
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
            const SyncNote(
              'Open Sync on both devices, on the same Wi-Fi. Show a code on '
              'one and type it on the other: each keeps the newer version '
              'of every score and setlist.',
            ),
            Row(
              spacing: 8,
              children: [
                Expanded(
                  child: SyncField(
                    label: 'Code',
                    hint: '6 digits',
                    keyboard: TextInputType.number,
                    formatters: [
                      FilteringTextInputFormatter.digitsOnly,
                      LengthLimitingTextInputFormatter(6),
                    ],
                    value: n.typedCode,
                    onChanged: (v) => n.typedCode = v,
                  ),
                ),
                _button('Sync', TablerIcons.refresh, n.syncing ? null : onJoin),
              ],
            ),
          ],
          if (n.status.isNotEmpty)
            Text(
              n.status,
              style: EncoreText.sans(
                size: 12.5,
                color: EncoreColors.white(0.6),
              ),
            ),
          Align(
            alignment: Alignment.centerLeft,
            child: n.hosting
                ? _button('Stop showing the code', TablerIcons.x, n.stop)
                : _button(
                    'Show a code instead',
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
