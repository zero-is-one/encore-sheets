import 'package:flutter_tabler_icons/flutter_tabler_icons.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/l10n/l10n.dart';
import '../../../core/sample_data/sample_library.dart';
import '../../../core/storage/db/search_db.dart' show hitEnd, hitStart;
import '../../../core/theme/encore_colors.dart';
import '../../../core/theme/encore_theme.dart';
import '../../../core/widgets/encore_switch.dart';
import '../../../core/widgets/encore_widgets.dart';
import '../../../core/widgets/open_pill.dart';
import '../reader_models.dart';
import '../settings/setting_entries.dart';
import '../widgets/reader_tools.dart';
import 'library_search.dart';
import 'note_search.dart';

/// A section's heading in capitals.
class SearchHeading extends StatelessWidget {
  const SearchHeading(this.text, {super.key});

  final String text;

  @override
  Widget build(BuildContext context) => SizedBox(
    height: 32,
    child: Align(
      alignment: AlignmentDirectional.centerStart,
      child: Text(
        text.toUpperCase(),
        maxLines: 1,
        overflow: TextOverflow.ellipsis,
        style: EncoreText.label(),
      ),
    ),
  );
}

/// Muted line shown where a section has nothing to list.
class SearchEmpty extends StatelessWidget {
  const SearchEmpty(this.text, {super.key});

  final String text;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
    child: Text(
      text,
      style: EncoreText.sans(
        size: TextSize.callout,
        color: EncoreColors.textMuted,
      ),
    ),
  );
}

/// A setlist's leading tile: a violet playlist glyph.
class SetlistTile extends StatelessWidget {
  const SetlistTile({this.size = 30, super.key});

  final double size;

  @override
  Widget build(BuildContext context) =>
      _IconTile(TablerIcons.playlist, setlist: true, size: size);
}

/// Second line of a setlist: how many scores it holds.
String setlistSub(BuildContext context, Setlist l) =>
    context.l10n.commonScoreCount(l.count);

/// Scores longer than this show how far in they were left as a bar.
const progressBarPages = 3;

/// The page [s] was left on, from 1; null for a score of one page or one
/// not read yet.
int? pageLeftOn(Score s) {
  final left = ReaderMemory.lastPage[s.id];
  return left == null || s.pages < 2 ? null : (left + 1).clamp(1, s.pages);
}

/// A score, setlist, tool or setting in a search list, tinted amber when
/// [selected] (where Enter goes). A score says the page it was left on
/// ("Page 3 of 8") and, past [progressBarPages] pages, shows it as a bar.
/// A tool's row shows a lock when Restrictions lock it; a setting's row
/// shows its switch, or its value and an arrow: up and down for a menu,
/// a chevron for a page.
class SearchItemRow extends StatelessWidget {
  const SearchItemRow({
    required this.item,
    required this.onTap,
    this.selected = false,
    super.key,
  });

  final SearchItem item;
  final VoidCallback onTap;
  final bool selected;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final item = this.item;
    final _RowParts parts = switch (item) {
      (score: final Score s, setlist: _, tool: _, setting: _, hit: final h?) =>
        (_noteTile(h.note), s.title, '', null, false),
      (score: final Score s, setlist: _, tool: _, setting: _, hit: _) => _score(
        l10n,
        s,
      ),
      (score: _, setlist: final Setlist l, tool: _, setting: _, hit: _) => (
        const SetlistTile(),
        l.name,
        setlistSub(context, l),
        null,
        l.active,
      ),
      (score: _, setlist: _, tool: final ReaderTool t, setting: _, hit: _) => (
        _IconTile(t.icon),
        t.label(l10n),
        t.group?.label(l10n) ?? l10n.toolsTitle,
        t.locked
            ? AppIcon(TablerIcons.lock, size: 14, color: EncoreColors.textMuted)
            : null,
        false,
      ),
      (score: _, setlist: _, tool: _, setting: final SettingEntry e, hit: _) =>
        (
          _IconTile(e.icon),
          e.label(l10n),
          e.category.title(l10n),
          _settingEnd(context, e),
          false,
        ),
      _ => _nothing,
    };
    final (leading, title, sub, trailing, lit) = parts;
    return Semantics(
      selected: selected,
      child: Tap(
        onTap: onTap,
        radius: 10,
        color: selected
            ? EncoreColors.amber.withValues(alpha: 0.14)
            : Colors.transparent,
        border: Border.all(
          color: selected
              ? EncoreColors.amber.withValues(alpha: 0.4)
              : Colors.transparent,
        ),
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
          child: Row(
            children: [
              if (leading != null) ...[leading, const SizedBox(width: 12)],
              Expanded(
                child: switch (item.hit) {
                  final h? when h.note != null => _noteTexts(
                    _noteWhere(l10n, title, h),
                    h,
                  ),
                  final h? => _hitTexts(
                    title,
                    l10n.findPage((h.page ?? 0) + 1),
                    h,
                  ),
                  null => _texts(title, sub),
                },
              ),
              if (lit) ...[
                const SizedBox(width: 10),
                const OpenPill(compact: true),
              ],
              if (trailing != null) ...[const SizedBox(width: 10), trailing],
            ],
          ),
        ),
      ),
    );
  }

  /// The picture for what a note is; null for a printed page's match.
  static Widget? _noteTile(NoteKind? kind) => switch (kind) {
    null => null,
    NoteKind.text => const _IconTile(TablerIcons.typography),
    NoteKind.bookmark => const _IconTile(TablerIcons.bookmark),
    NoteKind.practice => const _IconTile(TablerIcons.note),
    NoteKind.button => const _IconTile(TablerIcons.square_rounded),
  };

  /// What a note is, the score it's in and its page.
  static String _noteWhere(AppLocalizations l10n, String title, TextHit h) {
    final what = switch (h.note!) {
      NoteKind.text => l10n.searchNoteTyped(title),
      NoteKind.bookmark => l10n.searchNoteBookmark(title),
      NoteKind.practice => l10n.searchNotePractice(title),
      NoteKind.button => l10n.searchNoteButton(title),
    };
    return [what, if (h.page case final p?) l10n.findPage(p + 1)].join(' · ');
  }

  static const _RowParts _nothing = (null, '', '', null, false);

  /// A score's row parts: its composer and the page it was left on, with a
  /// bar for longer scores.
  static _RowParts _score(AppLocalizations l10n, Score s) {
    final page = pageLeftOn(s);
    final sub = [
      if (s.composer.isNotEmpty) s.composer,
      if (page != null) l10n.detailsPageOf(page, s.pages),
    ].join(' · ');
    final bar = page != null && s.pages > progressBarPages
        ? ScoreProgressBar(page / s.pages)
        : null;
    return (null, s.title, sub, bar, false);
  }

  /// The end of a setting's row: its switch, or its value and what a
  /// tap opens.
  static Widget _settingEnd(BuildContext context, SettingEntry e) {
    if (e.on case final on?) {
      // The row's tap flips it: the switch only shows the state.
      return EncoreSwitch(value: on, onTap: () {}, standalone: false);
    }
    final value = e.value(context);
    final menu = e.kind == SettingKind.choice;
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        if (value != null)
          ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 120),
            child: Text(
              value,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: EncoreText.sans(
                size: TextSize.footnote,
                color: EncoreColors.textMuted,
              ),
            ),
          ),
        const SizedBox(width: 4),
        AppIcon(
          menu ? TablerIcons.selector : TablerIcons.chevron_right,
          size: menu ? 11 : 14,
          directional: !menu,
          color: EncoreColors.iconFaint,
        ),
      ],
    );
  }
}

/// A row's leading picture, title, second line, trailing widget, and
/// whether it's open.
typedef _RowParts = (Widget?, String, String, Widget?, bool);

/// How far into a score it was left: a short white bar.
class ScoreProgressBar extends StatelessWidget {
  const ScoreProgressBar(this.fraction, {super.key});

  final double fraction;

  @override
  Widget build(BuildContext context) => Container(
    width: 44,
    height: 4,
    alignment: AlignmentDirectional.centerStart,
    decoration: BoxDecoration(
      color: EncoreColors.fillActive,
      borderRadius: BorderRadius.circular(2),
    ),
    child: FractionallySizedBox(
      widthFactor: fraction.clamp(0.0, 1.0),
      child: Container(
        decoration: BoxDecoration(
          color: EncoreColors.here,
          borderRadius: BorderRadius.circular(2),
        ),
      ),
    ),
  );
}

/// A rounded square holding [icon]: violet for setlists, gray for the
/// rest.
class _IconTile extends StatelessWidget {
  const _IconTile(this.icon, {this.setlist = false, this.size = 30});

  final IconData icon;
  final bool setlist;
  final double size;

  @override
  Widget build(BuildContext context) => Container(
    width: size,
    height: size,
    decoration: BoxDecoration(
      color: setlist
          ? EncoreColors.setlist.withValues(alpha: 0.15)
          : EncoreColors.fillRaised,
      borderRadius: BorderRadius.circular(8),
    ),
    alignment: Alignment.center,
    child: AppIcon(
      icon,
      size: 15,
      color: setlist ? EncoreColors.setlist : EncoreColors.textSecondary,
    ),
  );
}

/// [snippet] in pieces, its matches lit.
List<TextSpan> _snippetSpans(String snippet) {
  final lit = EncoreColors.matchStyle(const TextStyle());
  final spans = <TextSpan>[];
  for (final (i, part) in snippet.split(hitStart).indexed) {
    final end = i == 0 ? -1 : part.indexOf(hitEnd);
    if (end >= 0) {
      spans.add(TextSpan(text: part.substring(0, end), style: lit));
    }
    spans.add(TextSpan(text: part.substring(end + 1)));
  }
  return spans;
}

/// A note's lines: its words, the match lit, then [where] it is.
Widget _noteTexts(String where, TextHit hit) => Column(
  crossAxisAlignment: CrossAxisAlignment.start,
  mainAxisSize: MainAxisSize.min,
  children: [
    Text.rich(
      TextSpan(children: _snippetSpans(hit.snippet)),
      maxLines: 1,
      overflow: TextOverflow.ellipsis,
      style: EncoreText.sans(
        size: TextSize.body,
        weight: FontWeight.w500,
        color: Colors.white,
      ),
    ),
    Text(
      where,
      maxLines: 1,
      overflow: TextOverflow.ellipsis,
      style: EncoreText.sans(
        size: TextSize.footnote,
        color: EncoreColors.textMuted,
      ),
    ),
  ],
);

/// A page hit's lines: the score's title, then the page and the words
/// around the match, the match lit.
Widget _hitTexts(String title, String page, TextHit hit) {
  final muted = EncoreText.sans(
    size: TextSize.footnote,
    color: EncoreColors.textMuted,
  );
  final spans = [TextSpan(text: '$page · '), ..._snippetSpans(hit.snippet)];
  return Column(
    crossAxisAlignment: CrossAxisAlignment.start,
    mainAxisSize: MainAxisSize.min,
    children: [
      _texts(title, ''),
      Text.rich(
        TextSpan(style: muted, children: spans),
        maxLines: 1,
        overflow: TextOverflow.ellipsis,
      ),
    ],
  );
}

Widget _texts(String title, String sub) => Column(
  crossAxisAlignment: CrossAxisAlignment.start,
  mainAxisSize: MainAxisSize.min,
  children: [
    Text(
      title,
      maxLines: 1,
      overflow: TextOverflow.ellipsis,
      style: EncoreText.sans(
        size: TextSize.body,
        weight: FontWeight.w500,
        color: Colors.white,
      ),
    ),
    if (sub.isNotEmpty)
      Text(
        sub,
        maxLines: 1,
        overflow: TextOverflow.ellipsis,
        style: EncoreText.sans(
          size: TextSize.footnote,
          color: EncoreColors.textMuted,
        ),
      ),
  ],
);
