import 'package:flutter_tabler_icons/flutter_tabler_icons.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/l10n/l10n.dart';
import '../../../core/sample_data/sample_library.dart';
import '../../../core/theme/encore_colors.dart';
import '../../../core/theme/encore_theme.dart';
import '../../../core/widgets/encore_widgets.dart';
import '../../../core/widgets/score_cover.dart';

/// Properties pane of the score details: a file summary next to the cover,
/// then one row per field (title, composers, genres, tags, labels,
/// reference, rating, difficulty, time, key), each saved to the library
/// as it is edited.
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
  /// The score as the library has it now.
  Score get _score => Library.shared.tryById(widget.score.id) ?? widget.score;

  void _save(Score Function(Score s) change) {
    Library.shared.update(change(_score));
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
                  Text('Opened ${s.lastOpened(context.l10n).toLowerCase()}', style: muted),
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
        _field(
          TablerIcons.typography,
          'Title',
          _text(
            s.title,
            (v) => _save(
              (s) => s.copyWith(title: v.trim().isEmpty ? s.title : v.trim()),
            ),
          ),
        ),
        _field(
          TablerIcons.feather,
          'Composers',
          _text(
            s.composer,
            (v) => _save((s) => s.copyWith(composer: v.trim())),
          ),
        ),
        _field(
          TablerIcons.masks_theater,
          'Genres',
          _text(s.era, (v) => _save((s) => s.copyWith(era: v.trim()))),
        ),
        _field(
          TablerIcons.tags,
          'Tags',
          _text(
            s.tags.join(', '),
            (v) => _save((s) => s.copyWith(tags: _list(v))),
          ),
        ),
        _field(
          TablerIcons.tag,
          'Labels',
          _text(
            s.labels.join(', '),
            (v) => _save((s) => s.copyWith(labels: _list(v))),
          ),
        ),
        _field(
          TablerIcons.id,
          'Reference',
          _text(
            s.subtitle,
            (v) => _save((s) => s.copyWith(subtitle: v.trim())),
          ),
        ),
        _field(
          TablerIcons.star,
          'Rating',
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
          'Difficulty',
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
          'Time',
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
          'Key',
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

/// A one-line text field saved when editing ends (Enter, or leaving it),
/// only if the text changed.
class SavedField extends StatefulWidget {
  const SavedField({required this.initial, required this.onSave, super.key});

  final String initial;
  final ValueChanged<String> onSave;

  @override
  State<SavedField> createState() => _SavedFieldState();
}

class _SavedFieldState extends State<SavedField> {
  late final _text = TextEditingController(text: widget.initial);
  final _focus = FocusNode();

  @override
  void initState() {
    super.initState();
    _focus.addListener(() {
      if (!_focus.hasFocus) _commit();
    });
  }

  @override
  void didUpdateWidget(SavedField old) {
    super.didUpdateWidget(old);
    if (!_focus.hasFocus && widget.initial != _text.text) {
      _text.text = widget.initial;
    }
  }

  void _commit() {
    if (_text.text != widget.initial) widget.onSave(_text.text);
  }

  @override
  void dispose() {
    // Closed mid-edit: save after this frame, not while the tree is
    // being torn down.
    final text = _text.text;
    final save = widget.onSave;
    if (text != widget.initial) Future.microtask(() => save(text));
    _text.dispose();
    _focus.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => TextField(
    controller: _text,
    focusNode: _focus,
    onSubmitted: (_) => _commit(),
    cursorColor: EncoreColors.amber,
    style: EncoreText.sans(size: 13.5, color: EncoreColors.white(0.8)),
    decoration: InputDecoration.collapsed(
      hintText: 'Add',
      hintStyle: EncoreText.sans(size: 13.5, color: EncoreColors.white(0.25)),
    ),
  );
}

/// "3:05"-style length.
String formatLength(int seconds) =>
    '${seconds ~/ 60}:${(seconds % 60).toString().padLeft(2, '0')}';
