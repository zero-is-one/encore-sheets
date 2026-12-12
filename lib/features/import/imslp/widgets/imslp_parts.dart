import 'package:flutter_tabler_icons/flutter_tabler_icons.dart';
import 'package:intl/intl.dart';
import 'package:material_ui/material_ui.dart';

import '../../../../core/l10n/l10n.dart';
import '../../../../core/theme/encore_colors.dart';
import '../../../../core/theme/encore_theme.dart';
import '../../../../core/widgets/encore_widgets.dart';
import '../imslp_models.dart';

/// A small rounded label: a fact about a work or file.
class ImslpChip extends StatelessWidget {
  const ImslpChip(this.text, {this.icon, this.color, super.key});

  final String text;
  final IconData? icon;

  /// Tints the text and background (white : a quiet grey).
  final Color? color;

  @override
  Widget build(BuildContext context) {
    final fg = color ?? EncoreColors.textPrimary;
    return Container(
      height: 20,
      padding: const EdgeInsets.symmetric(horizontal: 7),
      decoration: BoxDecoration(
        color: color?.withValues(alpha: 0.14) ?? EncoreColors.fill,
        borderRadius: BorderRadius.circular(10),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        spacing: 4,
        children: [
          if (icon != null) AppIcon(icon!, size: 9, color: fg),
          Text(
            text,
            style: EncoreText.sans(
              size: TextSize.caption,
              weight: FontWeight.w500,
              color: fg,
            ),
          ),
        ],
      ),
    );
  }
}

/// [file]'s license, as a colored chip; red when it isn't free everywhere.
class ImslpLicenseChip extends StatelessWidget {
  const ImslpLicenseChip(this.file, {super.key});

  final ImslpFile file;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    if (file.restricted) {
      return ImslpChip(
        l10n.imslpRestricted,
        icon: TablerIcons.lock,
        color: EncoreColors.rose,
      );
    }
    return switch (file.license) {
      ImslpLicense.publicDomain => ImslpChip(
        l10n.imslpLicensePublicDomain,
        icon: TablerIcons.circle_check,
        color: EncoreColors.emerald,
      ),
      ImslpLicense.creativeCommons => ImslpChip(
        l10n.imslpLicenseCreativeCommons,
        icon: TablerIcons.creative_commons,
        color: EncoreColors.sky,
      ),
      ImslpLicense.other => ImslpChip(l10n.imslpLicenseOther),
    };
  }
}

/// [file]'s first page, or a blank sheet while it loads or if it can't.
class ImslpThumb extends StatelessWidget {
  const ImslpThumb(this.url, {this.width = 40, super.key});

  final Uri? url;
  final double width;

  @override
  Widget build(BuildContext context) {
    final blank = ColoredBox(
      color: EncoreColors.paperWhite.withValues(alpha: 0.9),
    );
    final u = url;
    return ClipRRect(
      borderRadius: BorderRadius.circular(3),
      child: SizedBox(
        width: width,
        height: width * 1.35,
        child: u == null
            ? blank
            : Image.network(
                u.toString(),
                fit: BoxFit.cover,
                alignment: Alignment.topCenter,
                errorBuilder: (_, _, _) => blank,
                frameBuilder: (_, child, frame, sync) =>
                    frame == null && !sync ? blank : child,
              ),
      ),
    );
  }
}

/// A row that opens something: [leading], a serif [title] over a quiet
/// [detail], and a chevron.
class ImslpRow extends StatelessWidget {
  const ImslpRow({
    required this.leading,
    required this.title,
    required this.detail,
    required this.onTap,
    super.key,
  });

  final Widget leading;
  final String title;
  final String detail;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) => Tap(
    onTap: onTap,
    radius: 12,
    child: ConstrainedBox(
      constraints: const BoxConstraints(minHeight: 56),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
        child: Row(
          spacing: 12,
          children: [
            leading,
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                spacing: 2,
                children: [
                  Text(
                    title,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: EncoreText.serif(size: TextSize.subhead),
                  ),
                  if (detail.isNotEmpty)
                    Text(
                      detail,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: EncoreText.sans(
                        size: TextSize.footnote,
                        color: EncoreColors.textMuted,
                      ),
                    ),
                ],
              ),
            ),
            AppIcon(
              TablerIcons.chevron_right,
              size: 13,
              color: EncoreColors.iconFaint,
              directional: true,
            ),
          ],
        ),
      ),
    ),
  );
}

/// A composer's initials in a circle: the search results' leading mark.
class ImslpInitials extends StatelessWidget {
  const ImslpInitials(this.composer, {super.key});

  /// "Last, First".
  final String composer;

  @override
  Widget build(BuildContext context) {
    final parts = composer.split(', ');
    final letters = [
      if (parts.length > 1 && parts[1].isNotEmpty) parts[1].characters.first,
      if (parts[0].isNotEmpty) parts[0].characters.first,
    ].join();
    return Container(
      width: 38,
      height: 38,
      alignment: Alignment.center,
      decoration: BoxDecoration(
        color: EncoreColors.fillRaised,
        shape: BoxShape.circle,
      ),
      child: Text(
        letters,
        style: EncoreText.serif(
          size: TextSize.callout,
          color: EncoreColors.textPrimary,
        ),
      ),
    );
  }
}

/// One PDF of a work: its first page, name, edition, license and size.
class ImslpFileRow extends StatelessWidget {
  const ImslpFileRow({required this.file, required this.onTap, super.key});

  final ImslpFile file;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final f = file;
    final pages = f.pages;
    final downloads = f.downloads;
    final edition = [
      if (f.credit.isNotEmpty) f.credit,
      if (f.publisher.isNotEmpty) f.publisher,
    ].join(' · ');
    return Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: Tap(
        onTap: onTap,
        radius: 12,
        color: EncoreColors.fillFaint,
        border: Border.all(color: EncoreColors.divider),
        child: Padding(
          padding: const EdgeInsets.all(10),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            spacing: 12,
            children: [
              ImslpThumb(f.thumbnail),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  spacing: 2,
                  children: [
                    Text(
                      f.name,
                      style: EncoreText.sans(
                        size: TextSize.callout,
                        weight: FontWeight.w600,
                      ),
                    ),
                    if (f.section.isNotEmpty) _quiet(f.section),
                    if (edition.isNotEmpty) _quiet(edition, lines: 2),
                    const SizedBox(height: 4),
                    Wrap(
                      spacing: 5,
                      runSpacing: 4,
                      children: [
                        ImslpLicenseChip(f),
                        if (pages != null)
                          ImslpChip(l10n.commonPageCount(pages)),
                        if (f.size.isNotEmpty) ImslpChip(f.size),
                        if (downloads != null)
                          ImslpChip(
                            NumberFormat.compact(locale: l10n.localeName)
                                .format(downloads),
                            icon: TablerIcons.download,
                          ),
                      ],
                    ),
                  ],
                ),
              ),
              Padding(
                padding: const EdgeInsets.only(top: 18),
                child: AppIcon(
                  TablerIcons.chevron_right,
                  size: 13,
                  color: EncoreColors.iconFaint,
                  directional: true,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _quiet(String text, {int lines = 1}) => Text(
    text,
    maxLines: lines,
    overflow: TextOverflow.ellipsis,
    style: EncoreText.sans(
      size: TextSize.caption,
      color: EncoreColors.textTertiary,
    ).copyWith(height: 1.4),
  );
}
