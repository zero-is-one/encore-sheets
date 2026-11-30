import 'package:font_awesome_flutter/font_awesome_flutter.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/sample_data/sample_library.dart';
import '../../../core/theme/encore_colors.dart';
import '../../../core/theme/encore_theme.dart';
import '../../../core/widgets/encore_widgets.dart';
import '../../../core/widgets/score_cover.dart';

/// Properties pane of the score details: a file summary next to the cover,
/// then one row per field (title, composers, genres, tags, labels,
/// reference, rating, difficulty, time, key). Edits aren't saved yet: the
/// library is sample data.
class DetailsProperties extends StatefulWidget {
  const DetailsProperties({
    required this.score,
    required this.page,
    required this.pageCount,
    super.key,
  });

  final Score score;
  final int page;
  final int pageCount;

  @override
  State<DetailsProperties> createState() => _DetailsPropertiesState();
}

class _DetailsPropertiesState extends State<DetailsProperties> {
  int _rating = 0;
  int _difficulty = 0;

  @override
  Widget build(BuildContext context) {
    final s = widget.score;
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
                  Text('${s.pages} pages · ~${s.minutes} min', style: muted),
                  Text('Opened ${s.lastOpened.toLowerCase()}', style: muted),
                  Text(
                    'Page ${widget.page + 1} of ${widget.pageCount}',
                    style: muted,
                  ),
                ],
              ),
            ),
          ],
        ),
        const SizedBox(height: 20),
        _field(FontAwesomeIcons.font, 'Title', _text(s.title)),
        _field(FontAwesomeIcons.feather, 'Composers', _text(s.composer)),
        _field(FontAwesomeIcons.masksTheater, 'Genres', _text(s.era)),
        _field(FontAwesomeIcons.tags, 'Tags', _text(s.tags.join(', '))),
        _field(FontAwesomeIcons.tag, 'Labels', _text('')),
        _field(FontAwesomeIcons.idCard, 'Reference', _text(s.subtitle)),
        _field(
          FontAwesomeIcons.star,
          'Rating',
          _scale(
            _rating,
            5,
            (v) => setState(() => _rating = v),
            (on) => Fa(
              on ? FontAwesomeIcons.solidStar : FontAwesomeIcons.star,
              size: 14,
              color: on ? EncoreColors.amber : EncoreColors.white(0.25),
            ),
          ),
        ),
        _field(
          FontAwesomeIcons.circleHalfStroke,
          'Difficulty',
          _scale(
            _difficulty,
            3,
            (v) => setState(() => _difficulty = v),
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
        _field(FontAwesomeIcons.stopwatch, 'Time', _text('${s.minutes}:00')),
        _field(FontAwesomeIcons.music, 'Key', _text('')),
      ],
    );
  }

  /// One property row: icon, label, then the editor.
  Widget _field(FaIconData icon, String label, Widget value) => Container(
    height: 48,
    decoration: BoxDecoration(
      border: Border(bottom: BorderSide(color: EncoreColors.white(0.07))),
    ),
    child: Row(
      children: [
        SizedBox(
          width: 22,
          child: Fa(icon, size: 13, color: EncoreColors.white(0.55)),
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

  Widget _text(String initial) => TextFormField(
    initialValue: initial,
    cursorColor: EncoreColors.amber,
    style: EncoreText.sans(size: 13.5, color: EncoreColors.white(0.8)),
    decoration: InputDecoration.collapsed(
      hintText: 'Add',
      hintStyle: EncoreText.sans(size: 13.5, color: EncoreColors.white(0.25)),
    ),
  );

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
