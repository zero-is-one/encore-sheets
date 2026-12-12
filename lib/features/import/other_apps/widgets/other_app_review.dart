import 'package:flutter_tabler_icons/flutter_tabler_icons.dart';
import 'package:intl/intl.dart';
import 'package:material_ui/material_ui.dart';

import '../../../../core/l10n/l10n.dart';
import '../../../../core/theme/encore_colors.dart';
import '../../../../core/theme/encore_theme.dart';
import '../../../../core/widgets/encore_widgets.dart';
import '../../../backup/backup_actions.dart';
import '../../cloud/widgets/cloud_dialog.dart';
import '../other_app.dart';

/// The dialog's heading: which app's backup, and its name.
class OtherAppHeading extends StatelessWidget {
  const OtherAppHeading({required this.app, required this.name, super.key});

  final OtherApp app;
  final String name;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    return Row(
      spacing: 12,
      children: [
        DecoratedBox(
          decoration: BoxDecoration(
            color: app.tint.withValues(alpha: 0.16),
            borderRadius: BorderRadius.circular(8),
          ),
          child: SizedBox.square(
            dimension: 36,
            child: Center(
              child: AppIcon(
                TablerIcons.arrows_exchange,
                size: 16,
                color: app.tint,
              ),
            ),
          ),
        ),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                l10n.importShelfBackup(app.label(l10n)).toUpperCase(),
                style: EncoreText.sans(
                  size: TextSize.caption,
                  weight: FontWeight.w600,
                  color: EncoreColors.textMuted,
                ).copyWith(letterSpacing: 1.4),
              ),
              CloudDialogTitle(name),
            ],
          ),
        ),
      ],
    );
  }
}

/// The parts of [backup] with a checkbox each, and its collections with
/// what they become.
class OtherAppPartsList extends StatelessWidget {
  const OtherAppPartsList({
    required this.backup,
    required this.chosen,
    required this.onToggle,
    required this.collectionsOn,
    required this.collectionsAs,
    required this.onCollectionsOn,
    required this.onCollectionsAs,
    super.key,
  });

  final OtherAppBackup backup;
  final Set<OtherAppPart> chosen;
  final ValueChanged<OtherAppPart> onToggle;
  final bool collectionsOn;
  final CollectionsAs collectionsAs;
  final VoidCallback onCollectionsOn;
  final ValueChanged<CollectionsAs> onCollectionsAs;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final number = formatCount(context);
    return DecoratedBox(
      decoration: BoxDecoration(
        color: EncoreColors.fill,
        borderRadius: BorderRadius.circular(12),
      ),
      child: Column(
        children: [
          for (final p in backup.parts)
            OtherAppCheckRow(
              label: p.label(l10n),
              trailing: Text(
                p == OtherAppPart.audio
                    ? formatBytes(backup.audioBytes, l10n.localeName)
                    : number(backup.count(p)),
                style: _muted,
              ),
              chosen: chosen.contains(p),
              onTap: () => onToggle(p),
            ),
          if (backup.collections > 0)
            OtherAppCheckRow(
              label: l10n.importOtherCollections(backup.collections),
              chosen: collectionsOn,
              onTap: onCollectionsOn,
              trailing: PopupMenuButton<CollectionsAs>(
                initialValue: collectionsAs,
                enabled: collectionsOn,
                onSelected: onCollectionsAs,
                tooltip: '',
                itemBuilder: (context) => [
                  for (final a in CollectionsAs.values)
                    PopupMenuItem(value: a, child: Text(_asLabel(l10n, a))),
                ],
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  spacing: 4,
                  children: [
                    Text(
                      _asLabel(l10n, collectionsAs),
                      style: EncoreText.sans(
                        size: TextSize.footnote,
                        weight: FontWeight.w500,
                        color: collectionsOn
                            ? EncoreColors.textPrimary
                            : EncoreColors.disabledText,
                      ),
                    ),
                    AppIcon(
                      TablerIcons.chevron_down,
                      size: 13,
                      color: collectionsOn
                          ? EncoreColors.textTertiary
                          : EncoreColors.disabledText,
                    ),
                  ],
                ),
              ),
            ),
        ],
      ),
    );
  }
}

String _asLabel(AppLocalizations l10n, CollectionsAs a) => switch (a) {
  CollectionsAs.tags => l10n.importOtherCollectionsTags,
  CollectionsAs.category => l10n.importOtherCollectionsCategory,
  CollectionsAs.libraries => l10n.importOtherCollectionsLibraries,
};

final _muted = EncoreText.sans(
  size: TextSize.footnote,
  color: EncoreColors.textTertiary,
);

/// Formats counts in the user's language.
String Function(int) formatCount(BuildContext context) {
  final locale = context.l10n.localeName;
  return (n) => NumberFormat.decimalPattern(locale).format(n);
}

/// Titles also in the library, each ticked to import it as well.
class OtherAppSameTitles extends StatelessWidget {
  const OtherAppSameTitles({
    required this.titles,
    required this.skipped,
    required this.onToggle,
    super.key,
  });

  final List<String> titles;
  final Set<String> skipped;
  final ValueChanged<String> onToggle;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      spacing: 8,
      children: [
        Text(
          l10n.importOtherSameTitles(titles.length),
          style: EncoreText.sans(size: TextSize.body, weight: FontWeight.w600),
        ),
        Text(l10n.importOtherSameTitlesNote, style: _muted),
        ConstrainedBox(
          constraints: const BoxConstraints(maxHeight: 300),
          child: DecoratedBox(
            decoration: BoxDecoration(
              color: EncoreColors.fill,
              borderRadius: BorderRadius.circular(12),
            ),
            child: ListView(
              shrinkWrap: true,
              children: [
                for (final t in titles)
                  OtherAppCheckRow(
                    label: t,
                    chosen: !skipped.contains(t),
                    onTap: () => onToggle(t),
                  ),
              ],
            ),
          ),
        ),
      ],
    );
  }
}

/// A row with a checkbox, a label and something at its end.
class OtherAppCheckRow extends StatelessWidget {
  const OtherAppCheckRow({
    required this.label,
    required this.chosen,
    required this.onTap,
    this.trailing,
    super.key,
  });

  final String label;
  final bool chosen;
  final VoidCallback onTap;
  final Widget? trailing;

  @override
  Widget build(BuildContext context) => Semantics(
    checked: chosen,
    child: Tap(
      onTap: onTap,
      radius: 12,
      child: ConstrainedBox(
        constraints: const BoxConstraints(minHeight: 44),
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 12),
          child: Row(
            spacing: 10,
            children: [
              Container(
                width: 18,
                height: 18,
                decoration: BoxDecoration(
                  color: chosen ? EncoreColors.amber : null,
                  borderRadius: BorderRadius.circular(5),
                  border: chosen
                      ? null
                      : Border.all(color: EncoreColors.iconFaint, width: 1.5),
                ),
                child: chosen
                    ? const AppIcon(
                        TablerIcons.check,
                        size: 13,
                        color: EncoreColors.ink,
                      )
                    : null,
              ),
              Expanded(
                child: Text(
                  label,
                  style: EncoreText.sans(size: TextSize.callout),
                ),
              ),
              ?trailing,
            ],
          ),
        ),
      ),
    ),
  );
}
