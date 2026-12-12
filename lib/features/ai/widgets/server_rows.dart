import 'dart:async';

import 'package:flutter/services.dart';
import 'package:flutter_tabler_icons/flutter_tabler_icons.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/l10n/l10n.dart';
import '../../../core/theme/encore_colors.dart';
import '../../../core/theme/encore_theme.dart';
import '../../../core/widgets/app_toast.dart';
import '../../../core/widgets/encore_widgets.dart';
import '../ai_models.dart';
import '../ai_store.dart';

/// Rows in one rounded box with dividers, like a settings group without
/// its title.
class AiRowBox extends StatelessWidget {
  const AiRowBox(this.rows, {super.key});

  final List<Widget> rows;

  @override
  Widget build(BuildContext context) => Container(
    decoration: BoxDecoration(
      color: EncoreColors.fill,
      borderRadius: BorderRadius.circular(14),
    ),
    child: Column(
      children: [
        for (final (i, row) in rows.indexed) ...[
          if (i > 0) Divider(height: 1, color: EncoreColors.divider),
          row,
        ],
      ],
    ),
  );
}

/// A one-line row: [leading] in the icon column, then [children].
class _Row extends StatelessWidget {
  const _Row({required this.leading, required this.children});

  final Widget leading;
  final List<Widget> children;

  @override
  Widget build(BuildContext context) => SizedBox(
    height: 46,
    child: Padding(
      padding: const EdgeInsetsDirectional.fromSTEB(14, 0, 6, 0),
      child: Row(
        children: [
          SizedBox(width: 22, child: Center(child: leading)),
          const SizedBox(width: 12),
          ...children,
        ],
      ),
    ),
  );
}

/// A small borderless icon button with a tooltip.
class _IconAction extends StatelessWidget {
  const _IconAction({
    required this.icon,
    required this.tooltip,
    required this.onTap,
  });

  final IconData icon;
  final String tooltip;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => RoundIconButton(
    icon: icon,
    tooltip: tooltip,
    size: 36,
    iconSize: 16,
    background: Colors.transparent,
    foreground: EncoreColors.textSecondary,
    onTap: onTap,
  );
}

/// The server's address with a green dot, the request count and Copy.
class AiAddressRow extends StatelessWidget {
  const AiAddressRow({
    required this.address,
    required this.requests,
    super.key,
  });

  final String address;
  final int requests;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    return _Row(
      leading: Container(
        width: 8,
        height: 8,
        decoration: const BoxDecoration(
          color: EncoreColors.emerald,
          shape: BoxShape.circle,
        ),
      ),
      children: [
        Expanded(
          child: SelectableText(
            address,
            maxLines: 1,
            textDirection: TextDirection.ltr,
            style: EncoreText.sans(
              size: TextSize.callout,
              weight: FontWeight.w500,
            ),
          ),
        ),
        const SizedBox(width: 8),
        Text(
          l10n.aiRequests(requests),
          style: EncoreText.sans(
            size: TextSize.footnote,
            color: EncoreColors.textMuted,
          ),
        ),
        _IconAction(
          icon: TablerIcons.copy,
          tooltip: l10n.commonCopy,
          onTap: () async {
            await Clipboard.setData(ClipboardData(text: address));
            if (context.mounted) showAppToast(context, l10n.aiAddressCopied);
          },
        ),
      ],
    );
  }
}

/// The connection code, the time it has left, and a button for a new
/// one. Without a live code: "New code".
class AiCodeRow extends StatefulWidget {
  const AiCodeRow({super.key});

  @override
  State<AiCodeRow> createState() => _AiCodeRowState();
}

class _AiCodeRowState extends State<AiCodeRow> {
  Timer? _tick;

  @override
  void initState() {
    super.initState();
    AiStore.shared.addListener(_sync);
    _sync();
  }

  @override
  void dispose() {
    AiStore.shared.removeListener(_sync);
    _tick?.cancel();
    super.dispose();
  }

  /// Ticks once a second while a code is live, so the countdown moves and
  /// the row notices when the code runs out.
  void _sync() {
    final live = AiStore.shared.codeValid;
    if (live && _tick == null) {
      _tick = Timer.periodic(const Duration(seconds: 1), (_) => _sync());
    } else if (!live) {
      _tick?.cancel();
      _tick = null;
    }
    if (mounted) setState(() {});
  }

  static String _clock(Duration d) {
    final s = d.inSeconds.clamp(0, 99 * 60);
    return '${s ~/ 60}:${(s % 60).toString().padLeft(2, '0')}';
  }

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final store = AiStore.shared;
    final muted = EncoreText.sans(
      size: TextSize.footnote,
      color: EncoreColors.textMuted,
    );
    final key = AppIcon(
      TablerIcons.key,
      size: 15,
      color: EncoreColors.textPrimary,
    );
    if (!store.codeValid) {
      final expired = store.code != null;
      return Tap(
        onTap: store.newCode,
        radius: 14,
        child: _Row(
          leading: key,
          children: [
            Expanded(
              child: Text(
                l10n.aiCodeLabel,
                style: EncoreText.sans(size: TextSize.body),
              ),
            ),
            if (expired) ...[
              Text(l10n.aiCodeExpired, style: muted),
              const SizedBox(width: 10),
            ],
            Text(
              l10n.aiNewCode,
              style: EncoreText.sans(
                size: TextSize.callout,
                color: EncoreColors.amber,
              ),
            ),
            const SizedBox(width: 8),
          ],
        ),
      );
    }
    final left = store.codeExpires!.difference(DateTime.now());
    return _Row(
      leading: key,
      children: [
        Text(l10n.aiCodeLabel, style: EncoreText.sans(size: TextSize.body)),
        const SizedBox(width: 10),
        Expanded(
          child: SelectableText(
            spacedCode(store.code!),
            maxLines: 1,
            textDirection: TextDirection.ltr,
            style: EncoreText.sans(
              size: TextSize.subhead,
              weight: FontWeight.w600,
              letterSpacing: 1.5,
            ).copyWith(fontFeatures: const [FontFeature.tabularFigures()]),
          ),
        ),
        Tooltip(
          message: l10n.aiCodeExpiresIn(_clock(left)),
          child: Text(
            _clock(left),
            style: muted.copyWith(
              fontFeatures: const [FontFeature.tabularFigures()],
              color: left.inSeconds < 60 ? EncoreColors.rose : null,
            ),
          ),
        ),
        _IconAction(
          icon: TablerIcons.refresh,
          tooltip: l10n.aiNewCode,
          onTap: store.newCode,
        ),
      ],
    );
  }
}
