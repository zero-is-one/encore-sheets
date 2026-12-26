import 'dart:async';

import 'package:flutter_tabler_icons/flutter_tabler_icons.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/l10n/l10n.dart';
import '../../../core/storage/app_storage.dart';
import '../../../core/theme/encore_colors.dart';
import '../../../core/theme/encore_theme.dart';
import '../../../core/unsaved_work.dart';
import '../../../core/widgets/encore_switch.dart';
import '../../../core/widgets/encore_widgets.dart';
import '../../../core/widgets/kept_popover.dart';
import '../annotation/rail/option_parts.dart';
import 'bookmark_items.dart';
import 'score_marks.dart';

/// Edits one bookmark in place in the Bookmarks popover: title, start
/// page, optional end page, color and "Separate piece". The color
/// row is the pen's: its last swatch opens the color picker. [onDone]
/// when finished, by Done or by leaving it any other way after a change;
/// [onDelete] removes it.
class BookmarkEditor extends StatefulWidget {
  const BookmarkEditor({
    required this.bookmark,
    required this.pageCount,
    required this.onKeep,
    required this.onDone,
    required this.onDelete,
    this.canBeItem = true,
    super.key,
  });

  final Bookmark bookmark;
  final int pageCount;

  /// Shows the own-item switch (off inside an item, which can't hold
  /// items).
  final bool canBeItem;

  /// Saves the bookmark as it is now; the editor stays open.
  final VoidCallback onKeep;
  final VoidCallback onDone;
  final VoidCallback onDelete;

  @override
  State<BookmarkEditor> createState() => _BookmarkEditorState();
}

class _BookmarkEditorState extends State<BookmarkEditor> with ReopenAware {
  late final _title = TextEditingController(text: widget.bookmark.title);

  Bookmark get _b => widget.bookmark;

  /// What the bookmark holds with the title as typed; [_was] as last saved.
  Object get _look =>
      (_title.text.trim(), _b.start, _b.end, _b.color, _b.ownItem, _b.item);
  late Object _was = _look;

  /// Done or Delete was tapped, or what was changed is being saved.
  bool _finished = false;

  late final AppLifecycleListener _life;

  @override
  void initState() {
    super.initState();
    _was;
    _life = AppLifecycleListener(onHide: _hidden);
    UnsavedWork.savers.add(_saveNow);
  }

  /// The app is closing, or something takes the reader away: like Done.
  Future<bool>? _saveNow() {
    if (!_finished && _look != _was) _save();
    return null;
  }

  /// The system may end the app while it's hidden.
  void _hidden() {
    if (_finished || _look == _was) return;
    _keepTitle();
    widget.onKeep();
    _was = _look;
    unawaited(AppStorage.flush());
  }

  @override
  void reopened() {}

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (!popoverShown) _left();
  }

  @override
  void dispose() {
    UnsavedWork.savers.remove(_saveNow);
    _life.dispose();
    _left();
    _title.dispose();
    super.dispose();
  }

  /// The popover was shut, or gone, without Done: keeps the changes, once
  /// this frame is built.
  void _left() {
    if (_finished || _look == _was) return;
    _finished = true;
    _keepTitle();
    final done = widget.onDone;
    WidgetsBinding.instance.addPostFrameCallback((_) => done());
  }

  void _save() {
    _finished = true;
    _keepTitle();
    widget.onDone();
  }

  void _keepTitle() {
    final t = _title.text.trim();
    if (t.isNotEmpty) _b.title = t;
  }

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final last = widget.pageCount - 1;
    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(8, 4, 8, 8),
          child: Text(l10n.bookmarkEditTitle, style: EncoreText.label()),
        ),
        TextField(
          controller: _title,
          autofocus: true,
          onSubmitted: (_) => _save(),
          style: EncoreText.sans(size: TextSize.body),
          decoration: InputDecoration(
            isDense: true,
            filled: true,
            fillColor: EncoreColors.fill,
            border: OutlineInputBorder(
              borderRadius: BorderRadius.circular(10),
              borderSide: BorderSide.none,
            ),
          ),
        ),
        const SizedBox(height: 10),
        _Stepper(
          label: l10n.bookmarkStartPage,
          value: '${_b.start + 1}',
          onStep: (d) => setState(() {
            _b.start = (_b.start + d).clamp(0, last);
            if (_b.end case final e? when e < _b.start) _b.end = _b.start;
          }),
        ),
        _Stepper(
          label: l10n.bookmarkEndPage,
          value: _b.end == null ? l10n.commonNone : '${_b.end! + 1}',
          onStep: (d) => setState(() {
            final next = (_b.end ?? _b.start) + d;
            _b.end = next <= _b.start && d < 0
                ? null
                : next.clamp(_b.start, last);
          }),
        ),
        OptionLabel(l10n.bookmarkColor),
        OptionColors(
          colors: markColors,
          selected: _b.color,
          onPick: (c) => setState(() => _b.color = c ?? _b.color),
          onCustom: (c) => setState(() => _b.color = c),
        ),
        if (widget.canBeItem) ...[
          const SizedBox(height: 10),
          Row(
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      l10n.bookmarkOwnItem,
                      style: EncoreText.sans(size: TextSize.callout),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      l10n.bookmarkOwnItemHint,
                      style: EncoreText.sans(
                        size: TextSize.caption,
                        color: EncoreColors.textMuted,
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 8),
              EncoreSwitch(
                value: hasOwnItem(_b),
                onTap: () =>
                    setState(() => setOwnItem(_b, on: !hasOwnItem(_b))),
              ),
            ],
          ),
        ],
        const SizedBox(height: 12),
        Row(
          children: [
            SoftButton(
              icon: TablerIcons.trash,
              label: l10n.commonDelete,
              height: 38,
              radius: 10,
              fontSize: 13,
              onTap: () {
                _finished = true;
                widget.onDelete();
              },
            ),
            const Spacer(),
            AmberButton(
              label: l10n.commonDone,
              height: 38,
              radius: 10,
              fontSize: 13,
              onTap: _save,
            ),
          ],
        ),
      ],
    );
  }
}

class _Stepper extends StatelessWidget {
  const _Stepper({
    required this.label,
    required this.value,
    required this.onStep,
  });

  final String label;
  final String value;
  final ValueChanged<int> onStep;

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      height: 40,
      child: Row(
        children: [
          Expanded(
            child: Text(
              label,
              style: EncoreText.sans(
                size: TextSize.footnote,
                color: EncoreColors.textTertiary,
              ),
            ),
          ),
          RoundIconButton(
            icon: TablerIcons.minus,
            tooltip: context.l10n.bookmarkStepEarlier(label),
            size: 30,
            background: EncoreColors.fillRaised,
            onTap: () => onStep(-1),
          ),
          SizedBox(
            width: 52,
            child: Text(
              value,
              textAlign: TextAlign.center,
              style: EncoreText.sans(
                size: TextSize.body,
                weight: FontWeight.w600,
              ),
            ),
          ),
          RoundIconButton(
            icon: TablerIcons.plus,
            tooltip: context.l10n.bookmarkStepLater(label),
            size: 30,
            background: EncoreColors.fillRaised,
            onTap: () => onStep(1),
          ),
        ],
      ),
    );
  }
}
