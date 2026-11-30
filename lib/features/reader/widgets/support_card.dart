import 'package:flutter_tabler_icons/flutter_tabler_icons.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/sample_data/sample_library.dart';
import '../../../core/theme/encore_colors.dart';
import '../../../core/theme/encore_theme.dart';
import '../../../core/widgets/encore_widgets.dart';
import '../marks/score_marks.dart';
import 'reader_dialogs.dart';
import 'support_pages.dart';

/// Support popup (Support at the bottom of the Tools menu): the app and
/// version, a summary of your library, then Support, About and Links
/// sections: the gesture guide, help, device information, feedback (sent
/// through the share sheet with the device details), privacy and release
/// notes.
class SupportCard extends StatelessWidget {
  const SupportCard({required this.onClose, this.onShowGuide, super.key});

  final VoidCallback onClose;

  /// Shows the gesture guide (Quick start guide).
  final VoidCallback? onShowGuide;

  /// Keep in step with `version` in pubspec.yaml.
  static const version = '1.0.0';

  @override
  Widget build(BuildContext context) {
    return ReaderDialog(
      eyebrow: 'HELP',
      title: 'Support',
      width: 440,
      onClose: onClose,
      children: [
        const SizedBox(height: 20),
        _header(),
        const SizedBox(height: 22),
        _label('SUPPORT'),
        _Group(
          onTap: (label) => _open(context, label),
          rows: const [
            (TablerIcons.circle_number_1, 'Quick start guide', false),
            (TablerIcons.book, 'User guide', false),
            (TablerIcons.bulb, 'Knowledge base', false),
            (TablerIcons.device_tablet, 'Device information', true),
            (TablerIcons.mail, 'Feedback and support', true),
          ],
        ),
        const SizedBox(height: 20),
        _label('ABOUT'),
        _Group(
          onTap: (label) => _open(context, label),
          rows: const [
            (TablerIcons.compass, 'Website', false),
            (TablerIcons.shield_lock, 'Privacy policy', false),
            (TablerIcons.news, 'Latest news', true),
          ],
        ),
        const SizedBox(height: 20),
        _label('LINKS'),
        _Group(
          onTap: (label) => _open(context, label),
          rows: const [(TablerIcons.list_details, 'Release notes', true)],
        ),
      ],
    );
  }

  Future<void> _open(BuildContext context, String label) => openSupportRow(
    context,
    label,
    version: version,
    onShowGuide: onShowGuide,
  );

  /// App mark, name and version, then the library summary.
  Widget _header() {
    final muted = EncoreText.sans(size: 12, color: EncoreColors.white(0.5));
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
              Text('Encore Sheets $version', style: EncoreText.serif(size: 20)),
              Text('© 2026 Encore Sheets', style: muted),
              const SizedBox(height: 14),
              Text(
                'Your library',
                style: EncoreText.sans(size: 14, weight: FontWeight.w600),
              ),
              const SizedBox(height: 4),
              stat('${Library.shared.scores.length} scores', ''),
              stat(
                '${Library.shared.scores.fold(0, (n, s) => n + ScoreMarks.of(s.id).bookmarks.length)} bookmarks',
                '',
              ),
              stat('${Library.shared.setlists.length} setlists', ''),
            ],
          ),
        ),
      ],
    );
  }

  Widget _label(String text) => Padding(
    padding: const EdgeInsets.fromLTRB(4, 0, 4, 8),
    child: Text(text, style: EncoreText.label(color: EncoreColors.white(0.45))),
  );
}

/// Rows in a rounded group, with dividers; a chevron on rows that open
/// another page.
class _Group extends StatelessWidget {
  const _Group({required this.rows, required this.onTap});

  final List<(IconData, String, bool)> rows;
  final ValueChanged<String> onTap;

  @override
  Widget build(BuildContext context) {
    return Container(
      decoration: BoxDecoration(
        color: EncoreColors.white(0.05),
        borderRadius: BorderRadius.circular(14),
      ),
      child: Column(
        children: [
          for (final (i, (icon, label, more)) in rows.indexed) ...[
            if (i > 0) Divider(height: 1, color: EncoreColors.white(0.06)),
            SizedBox(
              height: 46,
              child: Tap(
                onTap: () => onTap(label),
                radius: 14,
                child: Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 14),
                  child: Row(
                    children: [
                      AppIcon(icon, size: 15, color: EncoreColors.amber),
                      const SizedBox(width: 14),
                      Expanded(
                        child: Text(label, style: EncoreText.sans(size: 14)),
                      ),
                      if (more)
                        AppIcon(
                          TablerIcons.chevron_right,
                          size: 11,
                          color: EncoreColors.white(0.3),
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
