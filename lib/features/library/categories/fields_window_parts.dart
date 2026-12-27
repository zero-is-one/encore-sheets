import 'package:flutter_tabler_icons/flutter_tabler_icons.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/l10n/l10n.dart';
import '../../../core/theme/encore_colors.dart';
import '../../../core/theme/encore_theme.dart';
import '../../../core/values/value_vocab.dart';
import '../../../core/widgets/encore_widgets.dart';

/// A built-in field's name and icon in the Fields window.
extension FieldLook on ValueKind {
  String label(AppLocalizations l10n) => switch (this) {
    ValueKind.composers => l10n.browseFieldComposer,
    ValueKind.genres => l10n.browseFilterGenre,
    ValueKind.tags => l10n.browseFilterTags,
  };

  IconData get icon => switch (this) {
    ValueKind.composers => TablerIcons.feather,
    ValueKind.genres => TablerIcons.masks_theater,
    ValueKind.tags => TablerIcons.tags,
  };
}

/// A small window over the Fields one: [title] and Close, then [child].
class SmallWindow extends StatelessWidget {
  const SmallWindow({required this.title, required this.child, super.key});

  final String title;
  final Widget child;

  @override
  Widget build(BuildContext context) => Dialog(
    backgroundColor: Colors.transparent,
    elevation: 0,
    insetPadding: const EdgeInsets.all(20),
    child: ConstrainedBox(
      constraints: const BoxConstraints(maxWidth: 500, maxHeight: 620),
      child: FrostedPanel(
        padding: EdgeInsets.zero,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Padding(
              padding: const EdgeInsetsDirectional.fromSTEB(20, 14, 10, 6),
              child: Row(
                children: [
                  Expanded(
                    child: Text(
                      title,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: EncoreText.serif(size: TextSize.title),
                    ),
                  ),
                  Tap(
                    onTap: () => Navigator.of(context).pop(),
                    radius: 12,
                    tooltip: context.l10n.commonClose,
                    child: const Padding(
                      padding: EdgeInsets.all(11),
                      child: AppIcon(TablerIcons.x, size: 16),
                    ),
                  ),
                ],
              ),
            ),
            Flexible(child: child),
          ],
        ),
      ),
    ),
  );
}

/// A small heading over a part of the window, with [trailing] at its end.
class FieldsHeading extends StatelessWidget {
  const FieldsHeading(this.text, {this.icon, this.trailing, super.key});

  final String text;

  /// Before the text, in the color of what the app suggests.
  final IconData? icon;
  final Widget? trailing;

  @override
  Widget build(BuildContext context) => Row(
    spacing: 7,
    children: [
      if (icon case final icon?)
        AppIcon(icon, size: 14, color: EncoreColors.sky),
      Expanded(
        child: Semantics(
          header: true,
          child: Text(text.toUpperCase(), style: EncoreText.label()),
        ),
      ),
      ?trailing,
    ],
  );
}

/// The box of a name that can be ticked.
class TickIcon extends StatelessWidget {
  const TickIcon({required this.on, super.key});

  final bool on;

  @override
  Widget build(BuildContext context) => AppIcon(
    on ? TablerIcons.square_check : TablerIcons.square,
    size: 20,
    color: on ? EncoreColors.amber : EncoreColors.textMuted,
  );
}

/// A text button: amber, or [quiet]. [icon] goes before it.
class FieldsLink extends StatelessWidget {
  const FieldsLink({
    required this.label,
    required this.onTap,
    this.icon,
    this.quiet = false,
    super.key,
  });

  final String label;
  final VoidCallback onTap;
  final IconData? icon;
  final bool quiet;

  @override
  Widget build(BuildContext context) {
    final color = quiet ? EncoreColors.textSecondary : EncoreColors.amber;
    return Tap(
      onTap: onTap,
      radius: 8,
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 10),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          spacing: 8,
          children: [
            if (icon case final icon?) AppIcon(icon, size: 15, color: color),
            Flexible(
              child: Text(
                label,
                style: EncoreText.sans(size: TextSize.callout, color: color),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
