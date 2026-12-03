import 'package:flutter_tabler_icons/flutter_tabler_icons.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/l10n/l10n.dart';
import '../../../core/sample_data/sample_library.dart';
import '../../../core/theme/encore_colors.dart';
import '../../../core/theme/encore_theme.dart';
import '../../../core/widgets/encore_widgets.dart';
import '../../../core/widgets/score_cover.dart';
import '../marks/bookmark_items.dart';
import 'saved_field.dart';

/// Properties pane of the score details: a file summary next to the cover,
/// then one row per field (title, composers, genres, tags, labels,
/// reference, rating, difficulty, time, key), each saved to the library
/// as it is edited.
class DetailsProperties extends StatefulWidget {
  const DetailsProperties({
    required this.score,
    this.page,
    this.pageCount,
    super.key,
  });

  final Score score;

  /// The reader's 0-based page and page count, when [score] is open.
  final int? page;
  final int? pageCount;

  @override
  State<DetailsProperties> createState() => _DetailsPropertiesState();
}

class _DetailsPropertiesState extends State<DetailsProperties> {
  /// The score as the library has it now.
  Score get _score => Library.shared.tryById(widget.score.id) ?? widget.score;

  void _save(Score Function(Score s) change) {
    final before = _score;
    final after = change(before);
    Library.shared.update(after);
    // An item and the bookmark it was made from keep the same name.
    if (after.isItem && after.title != before.title) {
      renameItemBookmark(after, after.title);
    }
    if (mounted) setState(() {});
  }

  static List<String> _list(String v) => [
    for (final t in v.split(','))
      if (t.trim().isNotEmpty) t.trim(),
  ];

  /// '3:10' or '3' (minutes) as seconds; null if empty or unreadable.
  static int? _seconds(String v) {
    final m = RegExp(r'^\s*(\d+)(?::(\d{1,2}))?\s*$').firstMatch(v);
    if (m == null) return null;
    return int.parse(m[1]!) * 60 + int.parse(m[2] ?? '0');
  }

  @override
  Widget build(BuildContext context) {
    final s = _score;
    final l10n = context.l10n;
    final muted = EncoreText.sans(size: 12, color: EncoreColors.white(0.5));
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            SizedBox(width: 96, child: ScoreCover(score: s)),
            const SizedBox(width: 18),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    '${s.title}.pdf',
                    style: EncoreText.sans(size: 14, weight: FontWeight.w600),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    l10n.detailsFileSummary(s.pages, s.minutes),
                    style: muted,
                  ),
                  Text(
                    l10n.detailsOpened(s.lastOpened(l10n).toLowerCase()),
                    style: muted,
                  ),
                  if ((widget.page, widget.pageCount) case (
                    final page?,
                    final count?,
                  ))
                    Text(l10n.detailsPageOf(page + 1, count), style: muted),
                ],
              ),
            ),
          ],
        ),
        const SizedBox(height: 20),
        _field(
          TablerIcons.typography,
          l10n.detailsFieldTitle,
          _text(
            s.title,
            (v) => _save(
              (s) => s.copyWith(title: v.trim().isEmpty ? s.title : v.trim()),
            ),
          ),
        ),
        _field(
          TablerIcons.feather,
          l10n.detailsFieldComposers,
          _text(
            s.composer,
            (v) => _save((s) => s.copyWith(composer: v.trim())),
          ),
        ),
        _field(
          TablerIcons.masks_theater,
          l10n.detailsFieldGenres,
          _text(s.era, (v) => _save((s) => s.copyWith(era: v.trim()))),
        ),
        _field(
          TablerIcons.tags,
          l10n.detailsFieldTags,
          _text(
            s.tags.join(', '),
            (v) => _save((s) => s.copyWith(tags: _list(v))),
          ),
        ),
        _field(
          TablerIcons.tag,
          l10n.detailsFieldLabels,
          _text(
            s.labels.join(', '),
            (v) => _save((s) => s.copyWith(labels: _list(v))),
          ),
        ),
        _field(
          TablerIcons.id,
          l10n.detailsFieldReference,
          _text(
            s.subtitle,
            (v) => _save((s) => s.copyWith(subtitle: v.trim())),
          ),
        ),
        _field(
          TablerIcons.star,
          l10n.detailsFieldRating,
          _scale(
            s.rating,
            5,
            (v) => _save((s) => s.copyWith(rating: v)),
            (on) => AppIcon(
              on ? TablerIcons.star_filled : TablerIcons.star,
              size: 14,
              color: on ? EncoreColors.amber : EncoreColors.white(0.25),
            ),
          ),
        ),
        _field(
          TablerIcons.circle_half,
          l10n.detailsFieldDifficulty,
          _scale(
            s.difficulty,
            3,
            (v) => _save((s) => s.copyWith(difficulty: v)),
            (on) => Container(
              width: 12,
              height: 12,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                color: on ? EncoreColors.amber : EncoreColors.white(0.2),
              ),
            ),
          ),
        ),
        _field(
          TablerIcons.stopwatch,
          l10n.detailsFieldTime,
          _text(
            formatLength(s.lengthSeconds),
            (v) => _save(
              (s) => _seconds(v) == null
                  ? s.copyWith(clearSeconds: true)
                  : s.copyWith(seconds: _seconds(v)),
            ),
          ),
        ),
        _field(
          TablerIcons.music,
          l10n.detailsFieldKey,
          _text(
            s.keySignature,
            (v) => _save((s) => s.copyWith(keySignature: v.trim())),
          ),
        ),
      ],
    );
  }

  /// One property row: icon, label, then the editor.
  Widget _field(IconData icon, String label, Widget value) => Container(
    height: 48,
    decoration: BoxDecoration(
      border: Border(bottom: BorderSide(color: EncoreColors.white(0.07))),
    ),
    child: Row(
      children: [
        SizedBox(
          width: 22,
          child: AppIcon(icon, size: 13, color: EncoreColors.white(0.55)),
        ),
        const SizedBox(width: 10),
        SizedBox(
          width: 100,
          child: Text(
            label,
            style: EncoreText.sans(size: 13.5, weight: FontWeight.w500),
          ),
        ),
        Expanded(child: value),
      ],
    ),
  );

  Widget _text(String initial, ValueChanged<String> onSave) =>
      SavedField(initial: initial, onSave: onSave);

  /// Tappable scale ([max] marks); tapping the current value clears it.
  Widget _scale(
    int value,
    int max,
    ValueChanged<int> onChanged,
    Widget Function(bool on) mark,
  ) => Row(
    children: [
      for (var i = 1; i <= max; i++)
        Tap(
          onTap: () => onChanged(value == i ? 0 : i),
          radius: 6,
          child: Padding(
            padding: const EdgeInsets.all(5),
            child: mark(i <= value),
          ),
        ),
    ],
  );
}

/// "3:05"-style length.
String formatLength(int seconds) =>
    '${seconds ~/ 60}:${(seconds % 60).toString().padLeft(2, '0')}';
