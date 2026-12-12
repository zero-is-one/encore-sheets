import 'package:flutter_tabler_icons/flutter_tabler_icons.dart';
import 'package:material_ui/material_ui.dart';

import '../../l10n/l10n.dart';
import '../../theme/encore_colors.dart';
import '../../theme/encore_theme.dart';
import '../../values/value_match.dart';
import '../encore_widgets.dart';

/// A row of the values dropdown: a [heading], a [value] to pick (with how
/// many scores use it), or [create], adding what was typed.
typedef DropRow = ({String? heading, String? value, int count, bool create});

DropRow dropHeading(String text) =>
    (heading: text, value: null, count: 0, create: false);
DropRow dropValue(String value, int count) =>
    (heading: null, value: value, count: count, create: false);
DropRow dropCreate(String value) =>
    (heading: null, value: value, count: 0, create: true);

/// The list under a values field while typing on a desktop: [rows], the
/// [highlighted] pickable one (counting pickable rows only) marked, the
/// part matching [query] in amber. Tapping a row picks it.
class ValuesDropdown extends StatelessWidget {
  const ValuesDropdown({
    required this.rows,
    required this.highlighted,
    required this.query,
    required this.onPick,
    this.countLabel,
    super.key,
  });

  static const width = 300.0;

  final List<DropRow> rows;
  final int highlighted;
  final String query;
  final ValueChanged<DropRow> onPick;

  /// How a value's use count reads ("3 setlists"); null: "3 scores".
  final String Function(int count)? countLabel;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    var k = -1;
    return FrostedPanel(
      width: width,
      radius: 14,
      padding: const EdgeInsets.all(6),
      borderColor: EncoreColors.border,
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxHeight: 360),
        child: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              for (final r in rows)
                if (r.heading case final h?)
                  Padding(
                    padding: const EdgeInsets.fromLTRB(10, 8, 10, 4),
                    child: Text(h.toUpperCase(), style: EncoreText.label()),
                  )
                else
                  _row(context, l10n, r, ++k == highlighted),
            ],
          ),
        ),
      ),
    );
  }

  Widget _row(BuildContext context, AppLocalizations l10n, DropRow r, bool on) {
    final fg = r.create ? EncoreColors.amber : Colors.white;
    return Tap(
      onTap: () => onPick(r),
      radius: 9,
      color: on ? EncoreColors.fillRaised : Colors.transparent,
      child: Container(
        height: 40,
        padding: const EdgeInsets.symmetric(horizontal: 10),
        decoration: on
            ? const BoxDecoration(
                border: BorderDirectional(
                  start: BorderSide(color: EncoreColors.amber, width: 3),
                ),
              )
            : null,
        child: Row(
          spacing: 10,
          children: [
            AppIcon(
              r.create ? TablerIcons.plus : TablerIcons.tag,
              size: 14,
              color: r.create ? EncoreColors.amber : EncoreColors.textMuted,
            ),
            Expanded(
              child: r.create
                  ? Text(
                      l10n.valuesAddNew(r.value!),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: EncoreText.sans(size: TextSize.callout, color: fg),
                    )
                  : MatchText(r.value!, query),
            ),
            if (!r.create && r.count > 0)
              Text(
                countLabel?.call(r.count) ?? l10n.valuesScoreCount(r.count),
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
}

/// [value] with the part matching [query] in amber.
class MatchText extends StatelessWidget {
  const MatchText(this.value, this.query, {this.size = 13.5, super.key});

  final String value;
  final String query;
  final double size;

  @override
  Widget build(BuildContext context) {
    final style = EncoreText.sans(size: size);
    final q = query.trim();
    // Folding keeps lengths for most letters; when it doesn't (ß → ss),
    // nothing is marked.
    final at = q.isEmpty || foldValue(value).length != value.trim().length
        ? -1
        : foldValue(value).indexOf(foldValue(q));
    if (at < 0) {
      return Text(
        value,
        maxLines: 1,
        overflow: TextOverflow.ellipsis,
        style: style,
      );
    }
    final start = value.length - value.trimLeft().length + at;
    final end = (start + foldValue(q).length).clamp(start, value.length);
    return Text.rich(
      TextSpan(
        children: [
          TextSpan(text: value.substring(0, start)),
          TextSpan(
            text: value.substring(start, end),
            style: style.copyWith(
              color: EncoreColors.amber,
              fontWeight: FontWeight.w600,
            ),
          ),
          TextSpan(text: value.substring(end)),
        ],
      ),
      maxLines: 1,
      overflow: TextOverflow.ellipsis,
      style: style,
    );
  }
}
