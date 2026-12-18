import 'dart:async';

import 'package:flutter_tabler_icons/flutter_tabler_icons.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/l10n/l10n.dart';
import '../../../core/models/relative_time.dart';
import '../../../core/theme/encore_colors.dart';
import '../../../core/theme/encore_theme.dart';
import '../../../core/widgets/confirm_dialog.dart';
import '../../reader/settings/restrictions.dart';
import '../../reader/settings/settings_rows.dart';
import '../ai_store.dart';
import '../mcp_server.dart';
import 'server_rows.dart';

/// One box with the server switch, its address and the connection code;
/// then the paired assistants with Revoke and whether each may read the
/// practice log, and a line on how to connect.
class ServerSection extends StatelessWidget {
  const ServerSection({super.key});

  @override
  Widget build(BuildContext context) => ListenableBuilder(
    listenable: Listenable.merge([AiServer.changes, AiStore.shared]),
    builder: (context, _) => _body(context),
  );

  Widget _body(BuildContext context) {
    final server = AiServer.shared;
    final store = AiStore.shared;
    final l10n = context.l10n;
    final muted = EncoreText.sans(
      size: TextSize.footnote,
      color: EncoreColors.textTertiary,
    );
    final address = server.address;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (AiServer.locked)
          Padding(
            padding: const EdgeInsets.fromLTRB(4, 0, 4, 8),
            child: Text(l10n.aiServerLocked, style: muted),
          )
        else if (Restrictions.shared.locks(Restriction.connections))
          Padding(
            padding: const EdgeInsets.fromLTRB(4, 0, 4, 8),
            child: Text(l10n.aiServerWhileOpen, style: muted),
          ),
        AiRowBox([
          SettingsRow(
            icon: TablerIcons.server,
            label: l10n.aiServerToggle,
            toggle: store.enabled && server.running,
            onToggle: AiServer.locked
                ? null
                : () => unawaited(server.setOn(!server.running)),
          ),
          if (address != null)
            AiAddressRow(address: address, requests: server.requests),
          if (server.running) const AiCodeRow(),
        ]),
        if (server.error case final e?)
          Padding(
            padding: const EdgeInsets.fromLTRB(4, 6, 4, 0),
            child: Text(switch (e) {
              AiServerError.noNetwork => l10n.aiServerNoNetwork,
              AiServerError.portInUse => l10n.aiServerPortInUse(
                '${server.port}',
              ),
              AiServerError.startFailed => l10n.aiServerStartFailed(
                server.errorDetail,
              ),
            }, style: muted.copyWith(color: EncoreColors.rose)),
          ),
        SettingsGroup(
          title: l10n.aiAssistantsTitle,
          rows: [
            for (final a in store.assistants) ...[
              SettingsRow(
                icon: TablerIcons.sparkles,
                label: switch (a.lastSeen) {
                  final seen? => l10n.aiAssistantSeen(
                    a.name,
                    relativeTime(l10n, seen).toLowerCase(),
                  ),
                  null => l10n.aiAssistantPaired(
                    a.name,
                    relativeTime(l10n, a.connectedAt).toLowerCase(),
                  ),
                },
                action: l10n.aiRevoke,
                onTap: () async {
                  final ok = await confirmDestructive(
                    context,
                    title: l10n.aiRevokeTitle(a.name),
                    body: l10n.aiRevokeBody,
                    action: l10n.aiRevoke,
                  );
                  if (ok) store.revoke(a);
                },
              ),
              SettingsRow(
                icon: TablerIcons.chart_bar,
                label: l10n.aiPracticeLogAccess,
                toggle: a.practice,
                onToggle: () => store.setPractice(a, on: !a.practice),
              ),
            ],
            if (store.assistants.isEmpty)
              SettingsRow(
                icon: TablerIcons.plug_connected_x,
                label: l10n.aiNoAssistants,
              ),
          ],
        ),
      ],
    );
  }
}
