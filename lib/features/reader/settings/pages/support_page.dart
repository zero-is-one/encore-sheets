import 'package:flutter_tabler_icons/flutter_tabler_icons.dart';
import 'package:material_ui/material_ui.dart';

import '../../../../core/build_info.dart';
import '../../../../core/l10n/l10n.dart';
import '../../../../core/sample_data/sample_library.dart';
import '../../../../core/theme/encore_colors.dart';
import '../../../../core/theme/encore_theme.dart';
import '../../../../core/widgets/encore_widgets.dart';
import '../../marks/score_marks.dart';
import '../../widgets/support_pages.dart';

/// Settings › Support (the last category): the app and version, a
/// summary of your library, then Support, About and Links sections: the
/// user guide and help (pages of the website), the touch gestures guide
/// ([onGestures]), Report a problem, feedback and diagnostics (sent
/// through the share sheet with the device details), device information,
/// release notes, privacy, the website and its news. It scrolls with the
/// Settings pane, under the category's title.
class SupportPage extends StatelessWidget {
  const SupportPage({this.onGestures, super.key});

  /// Touch gestures: shows the gesture guide again (no row without it).
  final VoidCallback? onGestures;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    return Padding(
      padding: const EdgeInsets.fromLTRB(4, 0, 4, 16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          const SizedBox(height: 16),
          _header(l10n),
          const SizedBox(height: 22),
          _label(l10n.supportSectionSupport),
          _Group(
            onTap: (row) => _open(context, row),
            rows: [
              const (TablerIcons.book, SupportRow.userGuide, false),
              if (onGestures != null)
                const (TablerIcons.hand_finger, SupportRow.touchGestures, true),
              const (TablerIcons.bulb, SupportRow.knowledgeBase, false),
              const (TablerIcons.bug, SupportRow.reportProblem, true),
              const (TablerIcons.mail, SupportRow.feedback, true),
              const (TablerIcons.device_tablet, SupportRow.deviceInfo, true),
              const (TablerIcons.file_text, SupportRow.shareDiagnostics, true),
            ],
          ),
          const SizedBox(height: 20),
          _label(l10n.supportSectionAbout),
          _Group(
            onTap: (row) => _open(context, row),
            rows: const [
              (TablerIcons.list_details, SupportRow.releaseNotes, true),
              (TablerIcons.shield_lock, SupportRow.privacy, false),
            ],
          ),
          const SizedBox(height: 20),
          _label(l10n.supportSectionLinks),
          _Group(
            onTap: (row) => _open(context, row),
            rows: const [
              (TablerIcons.compass, SupportRow.website, false),
              (TablerIcons.news, SupportRow.latestNews, false),
            ],
          ),
        ],
      ),
    );
  }

  Future<void> _open(BuildContext context, SupportRow row) async {
    if (row == SupportRow.touchGestures) {
      onGestures?.call();
      return;
    }
    await openSupportRow(context, row);
  }

  /// App mark, name and version, then the library summary.
  Widget _header(AppLocalizations l10n) {
    final muted = EncoreText.sans(
      size: TextSize.footnote,
      color: EncoreColors.textMuted,
    );
    final lib = Library.shared;
    final bookmarks = lib.scores.fold(
      0,
      (n, s) => n + ScoreMarks.of(s.id).bookmarks.length,
    );
    Widget stat(String label, String value) => Padding(
      padding: const EdgeInsets.only(bottom: 2),
      child: Row(
        children: [
          SizedBox(width: 110, child: Text(label, style: muted)),
          Text(value, style: muted),
        ],
      ),
    );
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Container(
          width: 64,
          height: 64,
          decoration: BoxDecoration(
            color: EncoreColors.amber,
            borderRadius: BorderRadius.circular(16),
          ),
          child: const Center(
            child: AppIcon(
              TablerIcons.music,
              size: 26,
              color: EncoreColors.ink,
            ),
          ),
        ),
        const SizedBox(width: 16),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                l10n.supportVersion('Encore Sheets', BuildInfo.version),
                style: EncoreText.serif(size: TextSize.headline),
              ),
              if (BuildInfo.dev.isNotEmpty) Text(BuildInfo.dev, style: muted),
              Text('© 2026 Encore Sheets', style: muted),
              const SizedBox(height: 14),
              Text(
                l10n.supportYourLibrary,
                style: EncoreText.sans(
                  size: TextSize.body,
                  weight: FontWeight.w600,
                ),
              ),
              const SizedBox(height: 4),
              stat(l10n.supportStatScores(lib.scores.length), ''),
              stat(l10n.supportStatBookmarks(bookmarks), ''),
              stat(l10n.supportStatSetlists(lib.setlists.length), ''),
            ],
          ),
        ),
      ],
    );
  }

  Widget _label(String text) => Padding(
    padding: const EdgeInsets.fromLTRB(4, 0, 4, 8),
    child: Text(text, style: EncoreText.label()),
  );
}

/// Rows in a rounded group, with dividers; an arrow out on rows that open
/// the website, a chevron on rows that open another page.
class _Group extends StatelessWidget {
  const _Group({required this.rows, required this.onTap});

  final List<(IconData, SupportRow, bool)> rows;
  final ValueChanged<SupportRow> onTap;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    return Container(
      decoration: BoxDecoration(
        color: EncoreColors.fill,
        borderRadius: BorderRadius.circular(14),
      ),
      child: Column(
        children: [
          for (final (i, (icon, row, more)) in rows.indexed) ...[
            if (i > 0) Divider(height: 1, color: EncoreColors.divider),
            SizedBox(
              height: 46,
              child: Tap(
                onTap: () => onTap(row),
                radius: 14,
                child: Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 14),
                  child: Row(
                    children: [
                      AppIcon(icon, size: 15, color: EncoreColors.amber),
                      const SizedBox(width: 14),
                      Expanded(
                        child: Text(
                          row.label(l10n),
                          style: EncoreText.sans(size: TextSize.body),
                        ),
                      ),
                      if (row.page != null)
                        AppIcon(
                          TablerIcons.external_link,
                          size: 13,
                          color: EncoreColors.iconFaint,
                        )
                      else if (more)
                        AppIcon(
                          TablerIcons.chevron_right,
                          size: 11,
                          color: EncoreColors.iconFaint,
                          directional: true,
                        ),
                    ],
                  ),
                ),
              ),
            ),
          ],
        ],
      ),
    );
  }
}
