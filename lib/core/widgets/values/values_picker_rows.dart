import 'package:flutter_tabler_icons/flutter_tabler_icons.dart';
import 'package:material_ui/material_ui.dart';

import '../../l10n/l10n.dart';
import '../../theme/encore_colors.dart';
import '../../theme/encore_theme.dart';
import '../../values/value_match.dart';
import '../../values/values_edit.dart';
import '../encore_widgets.dart';
import 'values_dropdown.dart';

/// The picker sheet's list. Not searching: recent values, then every
/// value A–Z. Searching for [query]: a value spelled almost like it ("Did
/// you mean"), a row adding it (unless [only]), then the matches. Each
/// value is a checkbox row: ticked when all [of] scores have it, half
/// ticked with "2 of 5" when some do.
class ValuesPickerRows extends StatelessWidget {
  const ValuesPickerRows({
    required this.query,
    required this.vocab,
    required this.counts,
    required this.of,
    required this.recent,
    required this.only,
    required this.onToggle,
    required this.onCreate,
    super.key,
  });

  final String query;
  final Map<String, int> vocab;
  final ValueCounts counts;
  final int of;
  final List<String> recent;
  final bool only;
  final ValueChanged<String> onToggle;
  final ValueChanged<String> onCreate;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final q = query.trim();
    final rows = <Widget Function()>[];
    void heading(String t) => rows.add(
      () => Padding(
        padding: const EdgeInsets.fromLTRB(10, 14, 10, 4),
        child: Text(t.toUpperCase(), style: EncoreText.label()),
      ),
    );

    if (q.isEmpty) {
      final rec = [
        for (final v in recent)
          if (countOf(counts, v) < of && (!only || vocab.containsKey(v))) v,
      ];
      if (rec.isNotEmpty) {
        heading(l10n.valuesRecent);
        for (final v in rec) {
          rows.add(() => _row(context, v, ''));
        }
      }
      final all = vocab.keys.toList()
        ..sort((a, b) => foldValue(a).compareTo(foldValue(b)));
      heading('${l10n.valuesAll} · ${all.length}');
      for (final v in all) {
        rows.add(() => _row(context, v, ''));
      }
    } else {
      final near = nearValue(vocab, q);
      if (near != null) {
        heading(l10n.valuesDidYouMean);
        rows.add(() => _row(context, near, ''));
      }
      final exists =
          vocabSpelling(vocab, q) != null ||
          counts.keys.any((k) => sameValue(k, q));
      if (!only && !exists) rows.add(() => _createRow(l10n, q));
      final matches = matchValues(vocab, q, max: 60);
      for (final m in matches) {
        if (m.value != near) rows.add(() => _row(context, m.value, q));
      }
      if (only && matches.isEmpty) {
        rows.add(
          () => Padding(
            padding: const EdgeInsets.all(14),
            child: Text(
              l10n.valuesNoMatches,
              style: EncoreText.sans(
                size: TextSize.callout,
                color: EncoreColors.textMuted,
              ),
            ),
          ),
        );
      }
    }
    return ListView.builder(
      padding: const EdgeInsets.fromLTRB(8, 4, 8, 16),
      itemCount: rows.length,
      itemBuilder: (_, i) => rows[i](),
    );
  }

  Widget _row(BuildContext context, String v, String q) {
    final l10n = context.l10n;
    final c = countOf(counts, v);
    final all = c >= of, some = c > 0 && !all;
    final uses = vocab[v] ?? 0;
    return Tap(
      onTap: () => onToggle(v),
      radius: 10,
      child: Container(
        height: 44,
        padding: const EdgeInsets.symmetric(horizontal: 10),
        child: Row(
          spacing: 12,
          children: [
            Container(
              width: 22,
              height: 22,
              decoration: BoxDecoration(
                color: all
                    ? EncoreColors.amber
                    : some
                    ? EncoreColors.iconFaint
                    : Colors.transparent,
                borderRadius: BorderRadius.circular(6),
                border: all || some
                    ? null
                    : Border.all(color: EncoreColors.iconFaint, width: 1.5),
              ),
              child: all || some
                  ? AppIcon(
                      all ? TablerIcons.check : TablerIcons.minus,
                      size: 14,
                      color: all ? EncoreColors.ink : Colors.white,
                    )
                  : null,
            ),
            Expanded(child: MatchText(v, q, size: 14)),
            if (some)
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                decoration: BoxDecoration(
                  color: EncoreColors.amber.withValues(alpha: 0.16),
                  borderRadius: BorderRadius.circular(6),
                ),
                child: Text(
                  l10n.valuesPartOf(c, of),
                  style: EncoreText.sans(
                    size: TextSize.caption,
                    color: EncoreColors.amber,
                  ),
                ),
              ),
            if (uses > 0)
              Text(
                '$uses',
                style: EncoreText.sans(
                  size: TextSize.caption,
                  color: EncoreColors.textMuted,
                ),
              ),
          ],
        ),
      ),
    );
  }

  Widget _createRow(AppLocalizations l10n, String q) => Tap(
    onTap: () => onCreate(q),
    radius: 10,
    child: Container(
      height: 44,
      padding: const EdgeInsets.symmetric(horizontal: 10),
      child: Row(
        spacing: 12,
        children: [
          const SizedBox(
            width: 22,
            child: AppIcon(
              TablerIcons.plus,
              size: 16,
              color: EncoreColors.amber,
            ),
          ),
          Expanded(
            child: Text(
              l10n.valuesAddNew(q),
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: EncoreText.sans(
                size: TextSize.body,
                color: EncoreColors.amber,
              ),
            ),
          ),
        ],
      ),
    ),
  );
}

/// How many scores have [v] in [counts], whatever its case or accents.
int countOf(ValueCounts counts, String v) =>
    counts[v] ??
    counts.entries.where((e) => sameValue(e.key, v)).firstOrNull?.value ??
    0;
