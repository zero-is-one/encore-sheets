import 'dart:async';

import 'package:flutter/services.dart';
import 'package:flutter_tabler_icons/flutter_tabler_icons.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/l10n/l10n.dart';
import '../../../core/models/relative_time.dart';
import '../../../core/theme/encore_colors.dart';
import '../../../core/theme/encore_theme.dart';
import '../../../core/widgets/app_toast.dart';
import '../../../core/widgets/encore_widgets.dart';
import '../../reader/settings/pages/settings_controls.dart';
import '../../reader/settings/settings_rows.dart';
import '../ai_store.dart';
import '../mcp_server.dart';

/// The server switch, its address and status, the connection code, and
/// the paired assistants with Revoke.
class ServerSection extends StatelessWidget {
  const ServerSection({super.key});

  @override
  Widget build(BuildContext context) => ListenableBuilder(
    listenable: AiServer.changes,
    builder: (context, _) => _body(context),
  );

  Widget _body(BuildContext context) {
    final server = AiServer.shared;
    final store = AiStore.shared;
    final muted = EncoreText.sans(size: 12.5, color: EncoreColors.white(0.55));
    final address = server.address;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        SettingsGroup(
          title: 'SERVER',
          note: AiServer.locked
              ? 'Restrictions lock external connections.'
              : null,
          rows: [
            SettingsRow(
              icon: TablerIcons.server,
              label: 'Assistant server',
              toggle: store.enabled && server.running,
              onToggle: AiServer.locked
                  ? null
                  : () => unawaited(server.setOn(!server.running)),
            ),
          ],
        ),
        if (address != null) ...[
          const SizedBox(height: 10),
          _Address(address),
          const SizedBox(height: 6),
          Text(
            'Server running · ${server.requests} '
            '${server.requests == 1 ? 'request' : 'requests'}',
            style: muted,
          ),
        ],
        if (server.error case final e?) ...[
          const SizedBox(height: 6),
          Text(e, style: muted.copyWith(color: EncoreColors.rose)),
        ],
        if (server.running)
          SettingsBlock(
            title: 'CONNECTION CODE',
            child: store.codeValid
                ? Row(
                    children: [
                      SelectableText(
                        store.code!,
                        style: EncoreText.sans(
                          size: 20,
                          weight: FontWeight.w600,
                          letterSpacing: 1.5,
                        ),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Text(
                          'Type it in the browser page the assistant opens, '
                          'within 10 minutes. It works once.',
                          style: muted,
                        ),
                      ),
                    ],
                  )
                : SoftButton(
                    icon: TablerIcons.key,
                    label: 'Generate connection code',
                    height: 40,
                    radius: 12,
                    onTap: store.newCode,
                  ),
          ),
        SettingsGroup(
          title: 'CONNECTED ASSISTANTS',
          rows: [
            for (final a in store.assistants)
              SettingsRow(
                icon: TablerIcons.sparkles,
                label:
                    '${a.name} · '
                    '${a.lastSeen == null ? 'paired' : 'seen'} '
                    '${relativeTime(context.l10n, a.lastSeen ?? a.connectedAt).toLowerCase()}',
                action: 'Revoke',
                onTap: () => store.revoke(a),
              ),
            if (store.assistants.isEmpty)
              const SettingsRow(
                icon: TablerIcons.plug_connected_x,
                label: 'None connected',
              ),
          ],
        ),
      ],
    );
  }
}

class _Address extends StatelessWidget {
  const _Address(this.address);

  final String address;

  @override
  Widget build(BuildContext context) => Container(
    padding: const EdgeInsets.fromLTRB(14, 6, 6, 6),
    decoration: BoxDecoration(
      color: EncoreColors.white(0.06),
      borderRadius: BorderRadius.circular(10),
    ),
    child: Row(
      children: [
        Expanded(
          child: SelectableText(
            address,
            style: EncoreText.sans(size: 14, weight: FontWeight.w500),
          ),
        ),
        SoftButton(
          icon: TablerIcons.copy,
          label: 'Copy',
          height: 34,
          radius: 8,
          fontSize: 12.5,
          bordered: false,
          onTap: () async {
            await Clipboard.setData(ClipboardData(text: address));
            if (context.mounted) showAppToast(context, 'Address copied');
          },
        ),
      ],
    ),
  );
}
