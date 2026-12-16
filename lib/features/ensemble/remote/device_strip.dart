import 'package:flutter_tabler_icons/flutter_tabler_icons.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/l10n/l10n.dart';
import '../../../core/theme/encore_colors.dart';
import '../../../core/theme/encore_theme.dart';
import '../../../core/widgets/encore_widgets.dart';
import '../ensemble_peer.dart';

/// The connected devices along the bottom of the remote: each one's icon
/// turns with how it's held, with its page under it. A tap starts or
/// stops watching its screen.
class DeviceStrip extends StatelessWidget {
  const DeviceStrip({required this.peers, required this.onTap, super.key});

  final List<EnsemblePeer> peers;
  final ValueChanged<EnsemblePeer> onTap;

  @override
  Widget build(BuildContext context) {
    return SingleChildScrollView(
      scrollDirection: Axis.horizontal,
      padding: const EdgeInsets.symmetric(horizontal: 16),
      child: Row(
        spacing: 10,
        children: [for (final p in peers) _device(context, p)],
      ),
    );
  }

  Widget _device(BuildContext context, EnsemblePeer p) {
    final l10n = context.l10n;
    final s = p.status;
    final colour = !p.connected
        ? EncoreColors.textMuted
        : p.watched
        ? EncoreColors.amber
        : EncoreColors.textSecondary;
    return Semantics(
      button: true,
      selected: p.watched,
      label: s.portrait
          ? l10n.ensembleDevicePortrait(p.name)
          : l10n.ensembleDeviceLandscape(p.name),
      child: Tap(
        onTap: () => onTap(p),
        radius: 14,
        color: p.watched
            ? EncoreColors.amber.withValues(alpha: 0.14)
            : EncoreColors.fill,
        child: SizedBox(
          width: 96,
          height: 92,
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            spacing: 4,
            children: [
              AnimatedRotation(
                turns: s.portrait ? 0 : 0.25,
                duration: const Duration(milliseconds: 250),
                child: AppIcon(
                  TablerIcons.device_tablet,
                  size: 30,
                  color: colour,
                ),
              ),
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 6),
                child: Text(
                  p.name,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: EncoreText.sans(
                    size: TextSize.footnote,
                    weight: FontWeight.w600,
                    color: colour,
                  ),
                ),
              ),
              Text(
                !p.connected
                    ? l10n.ensembleReconnecting
                    : s.pages == 0
                    ? '–'
                    : l10n.ensembleFollowerPage(s.page + 1),
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: EncoreText.sans(
                  size: TextSize.caption,
                  color: EncoreColors.textMuted,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
