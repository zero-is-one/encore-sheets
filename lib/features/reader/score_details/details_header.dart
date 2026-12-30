import 'package:flutter_tabler_icons/flutter_tabler_icons.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/l10n/l10n.dart';
import '../../../core/phone.dart';
import '../../../core/sample_data/sample_library.dart';
import '../../../core/theme/encore_colors.dart';
import '../../../core/theme/encore_theme.dart';
import '../../../core/widgets/encore_widgets.dart';
import '../../midi/midi_hub.dart';
import '../marks/cover_markings.dart';
import 'details_title.dart';
import 'score_details_card.dart';

/// Top of the score details: a small cover (with a preview button over
/// it, given [onPreview]), the title (tap to rename), one line of facts
/// (composers, pages, the open page, when it was last opened), then
/// close, with New tab and New window as icons before it when given
/// ([onNewTab], [onNewWindow]: on a phone, where the tabs need their row).
/// Follows library edits to the score.
class DetailsHeader extends StatelessWidget {
  const DetailsHeader({
    required this.score,
    required this.onClose,
    this.page,
    this.pageCount,
    this.onPreview,
    this.onNewTab,
    this.onNewWindow,
    super.key,
  });

  final Score score;
  final int? page;
  final int? pageCount;
  final VoidCallback onClose;

  /// Preview, from the button over the cover (no button without it).
  final VoidCallback? onPreview;
  final VoidCallback? onNewTab;
  final VoidCallback? onNewWindow;

  @override
  Widget build(BuildContext context) => ListenableBuilder(
    listenable: Library.shared,
    builder: (context, _) => _content(context),
  );

  Widget _content(BuildContext context) {
    final s = Library.shared.tryById(score.id) ?? score;
    final l10n = context.l10n;
    final facts = [
      if (s.composers.isNotEmpty) s.composers.join(', '),
      l10n.commonPageCount(s.pages),
      if ((page, pageCount) case (final p?, final c?))
        l10n.detailsPageOf(p + 1, c),
      l10n.detailsOpened(s.lastOpened(l10n).toLowerCase()),
    ];
    final phone = PhoneScreen.either(context);
    return Padding(
      padding: phone
          ? const EdgeInsetsDirectional.fromSTEB(16, 12, 12, 0)
          : const EdgeInsetsDirectional.fromSTEB(28, 20, 16, 0),
      child: Row(
        crossAxisAlignment: phone
            ? CrossAxisAlignment.start
            : CrossAxisAlignment.center,
        children: [
          SizedBox(
            // Low, sideways: the header and tabs stay while the rest scrolls.
            width: PhoneScreen.sideways(context) ? 34 : 46,
            child: switch (onPreview) {
              final preview? => _PreviewCover(score: s, onTap: preview),
              null => MarkedScoreCover(score: s, shadow: false),
            },
          ),
          SizedBox(width: phone ? 12 : 16),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                DetailsTitle(key: ValueKey(s.id), score: s),
                const SizedBox(height: 4),
                Text(
                  facts.join(' · '),
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: EncoreText.sans(
                    size: TextSize.footnote,
                    color: EncoreColors.textTertiary,
                  ),
                ),
              ],
            ),
          ),
          if (onNewTab case final open?)
            _button(TablerIcons.browser_plus, l10n.tabsNew, open),
          if (onNewWindow case final open?)
            _button(TablerIcons.app_window, l10n.scoreWindowOpen, open),
          _button(TablerIcons.x, l10n.commonClose, onClose, iconSize: 14),
        ],
      ),
    );
  }

  Widget _button(
    IconData icon,
    String label,
    VoidCallback onTap, {
    double iconSize = 16,
  }) => Padding(
    padding: const EdgeInsetsDirectional.only(start: 8),
    child: RoundIconButton(
      icon: icon,
      tooltip: label,
      size: 36,
      iconSize: iconSize,
      background: EncoreColors.fillRaised,
      onTap: onTap,
    ),
  );
}

/// The sections as tabs under the header, the chosen one amber and
/// underlined. Setlists shows how many hold the score; MIDI a dot when
/// the score has MIDI set up. The tabs scroll sideways when the card is
/// narrow; on a phone they're closer, and upright they share out its width.
/// [onNewTab] and [onNewWindow], when given, are New tab and New
/// window buttons at the far end.
class DetailsTabs extends StatelessWidget {
  const DetailsTabs({
    required this.score,
    required this.section,
    required this.onSection,
    this.onNewTab,
    this.onNewWindow,
    super.key,
  });

  final Score score;
  final DetailsSection section;
  final ValueChanged<DetailsSection> onSection;
  final VoidCallback? onNewTab;
  final VoidCallback? onNewWindow;

  @override
  Widget build(BuildContext context) => ListenableBuilder(
    listenable: Listenable.merge([Library.shared, MidiHub.shared]),
    builder: (context, _) => _content(context),
  );

  Widget _content(BuildContext context) {
    final setlists = Library.shared.visibleSetlists
        .where((l) => l.scoreIds.contains(score.id))
        .length;
    final libraries =
        (Library.shared.tryById(score.id)?.libraries ?? score.libraries)
            .where((uid) => Library.shared.libraries.any((l) => l.uid == uid))
            .length;
    final midi = MidiHub.shared.scores[score.id]?.isEmpty == false;
    final phone = PhoneScreen.either(context);
    return Container(
      decoration: BoxDecoration(
        border: Border(bottom: BorderSide(color: EncoreColors.divider)),
      ),
      child: Row(
        children: [
          Expanded(
            child: LayoutBuilder(
              builder: (context, c) => SingleChildScrollView(
                scrollDirection: Axis.horizontal,
                padding: phone
                    ? const EdgeInsets.fromLTRB(8, 6, 8, 0)
                    : const EdgeInsetsDirectional.fromSTEB(20, 14, 8, 0),
                child: ConstrainedBox(
                  constraints: BoxConstraints(
                    minWidth: PhoneScreen.upright(context)
                        ? c.maxWidth - 16
                        : 0,
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      for (final s in DetailsSection.values.where(
                        detailsHasTab,
                      ))
                        _Tab(
                          label: s.label(context.l10n),
                          padding: phone ? 6 : 14,
                          on: s == detailsShown(section),
                          onTap: () => onSection(s),
                          badge: switch (s) {
                            DetailsSection.setlists when setlists > 0 => _count(
                              setlists,
                            ),
                            DetailsSection.libraries when libraries > 0 =>
                              _count(libraries),
                            DetailsSection.midi when midi => const _Dot(),
                            _ => null,
                          },
                        ),
                    ],
                  ),
                ),
              ),
            ),
          ),
          if (onNewTab != null || onNewWindow != null)
            Padding(
              padding: const EdgeInsetsDirectional.fromSTEB(0, 10, 20, 6),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                spacing: 8,
                children: [
                  if (onNewTab case final open?)
                    _EndButton(
                      icon: TablerIcons.browser_plus,
                      label: context.l10n.tabsNew,
                      onTap: open,
                    ),
                  if (onNewWindow case final open?)
                    _EndButton(
                      icon: TablerIcons.app_window,
                      label: context.l10n.scoreWindowOpen,
                      onTap: open,
                    ),
                ],
              ),
            ),
        ],
      ),
    );
  }

  Widget _count(int n) => Container(
    padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 1),
    decoration: BoxDecoration(
      color: EncoreColors.fillActive,
      borderRadius: BorderRadius.circular(9),
    ),
    child: Text(
      '$n',
      style: EncoreText.sans(
        size: TextSize.caption,
        color: EncoreColors.textPrimary,
      ),
    ),
  );
}

class _Tab extends StatelessWidget {
  const _Tab({
    required this.label,
    required this.on,
    required this.onTap,
    required this.padding,
    this.badge,
  });

  final String label;
  final bool on;
  final VoidCallback onTap;

  /// On either side of the label.
  final double padding;
  final Widget? badge;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      selected: on,
      button: true,
      child: InkWell(
        onTap: onTap,
        borderRadius: const BorderRadius.vertical(top: Radius.circular(10)),
        child: Container(
          height: 44,
          constraints: const BoxConstraints(minWidth: 40),
          padding: EdgeInsets.symmetric(horizontal: padding),
          decoration: BoxDecoration(
            border: Border(
              bottom: BorderSide(
                color: on ? EncoreColors.amber : Colors.transparent,
                width: 2,
              ),
            ),
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            mainAxisAlignment: MainAxisAlignment.center,
            spacing: 6,
            children: [
              Text(
                label,
                style: EncoreText.sans(
                  size: TextSize.callout,
                  weight: on ? FontWeight.w600 : FontWeight.w500,
                  color: on ? EncoreColors.amber : EncoreColors.textSecondary,
                ),
              ),
              ?badge,
            ],
          ),
        ),
      ),
    );
  }
}

/// The cover with a round eye button over it; tapping either opens the
/// preview.
class _PreviewCover extends StatelessWidget {
  const _PreviewCover({required this.score, required this.onTap});

  final Score score;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => Tooltip(
    message: context.l10n.browsePreview,
    child: Semantics(
      button: true,
      label: context.l10n.browsePreview,
      excludeSemantics: true,
      child: GestureDetector(
        onTap: onTap,
        child: MouseRegion(
          cursor: SystemMouseCursors.click,
          child: Stack(
            alignment: Alignment.center,
            children: [
              MarkedScoreCover(score: score, shadow: false),
              Container(
                width: 26,
                height: 26,
                decoration: BoxDecoration(
                  color: const Color(0xB3000000),
                  shape: BoxShape.circle,
                  border: Border.all(color: EncoreColors.iconFaint),
                ),
                child: const Center(
                  child: AppIcon(
                    TablerIcons.eye,
                    size: 14,
                    color: Colors.white,
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    ),
  );
}

/// Outlined pill at the end of the tabs row: New tab, or New window.
class _EndButton extends StatelessWidget {
  const _EndButton({
    required this.icon,
    required this.label,
    required this.onTap,
  });

  final IconData icon;
  final String label;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => Tap(
    onTap: onTap,
    radius: 16,
    border: Border.all(color: EncoreColors.fillStrong),
    child: Container(
      height: 32,
      padding: const EdgeInsets.symmetric(horizontal: 12),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        spacing: 6,
        children: [
          AppIcon(icon, size: 15, color: EncoreColors.textPrimary),
          Text(
            label,
            style: EncoreText.sans(
              size: TextSize.callout,
              color: EncoreColors.textPrimary,
            ),
          ),
        ],
      ),
    ),
  );
}

class _Dot extends StatelessWidget {
  const _Dot();

  @override
  Widget build(BuildContext context) => Container(
    width: 6,
    height: 6,
    decoration: const BoxDecoration(
      color: EncoreColors.amber,
      shape: BoxShape.circle,
    ),
  );
}
