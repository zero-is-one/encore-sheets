import 'package:material_ui/material_ui.dart';

import '../../../core/l10n/l10n.dart';
import '../../../core/sample_data/sample_library.dart';
import '../../../core/theme/encore_colors.dart';
import '../../../core/theme/encore_theme.dart';
import '../../../core/values/value_merges.dart';
import 'fields_window_parts.dart';

/// Opens the merges made in library [libraryUid], each with Undo, and the
/// names marked as not the same, each with Ask again.
Future<void> showPastMerges(BuildContext context, String libraryUid) =>
    showDialog<void>(
      context: context,
      barrierColor: EncoreColors.scrim,
      builder: (context) => SmallWindow(
        title: context.l10n.fieldsPast,
        child: ListenableBuilder(
          listenable: ValueMerges.shared,
          builder: (context, _) => _list(context, libraryUid),
        ),
      ),
    );

Widget _list(BuildContext context, String libraryUid) {
  final l10n = context.l10n;
  final merges = ValueMerges.shared;
  final made = merges.of(libraryUid);
  Widget none() => Padding(
    padding: const EdgeInsets.symmetric(vertical: 10),
    child: Text(
      l10n.fieldsNoneYet,
      style: EncoreText.sans(
        size: TextSize.callout,
        color: EncoreColors.textMuted,
      ),
    ),
  );
  return ListView(
    shrinkWrap: true,
    padding: const EdgeInsets.fromLTRB(20, 4, 20, 20),
    children: [
      if (made.isEmpty) none(),
      for (final m in made)
        _Row(
          title: m.into,
          detail: [
            m.kind.label(l10n),
            l10n.fieldsPastWas(m.from.join(', ')),
            l10n.categoriesScores(m.count),
          ].join(' · '),
          trailing: merges.isCovered(m)
              ? ConstrainedBox(
                  constraints: const BoxConstraints(maxWidth: 120),
                  child: Text(
                    l10n.fieldsUndoLater,
                    textAlign: TextAlign.end,
                    style: EncoreText.sans(
                      size: TextSize.footnote,
                      color: EncoreColors.textMuted,
                    ),
                  ),
                )
              : FieldsLink(
                  label: l10n.commonUndo,
                  onTap: () => Library.shared.undoMerge(m),
                ),
        ),
      const SizedBox(height: 18),
      FieldsHeading(l10n.fieldsNotSame),
      if (merges.apart.isEmpty) none(),
      for (final a in merges.apart)
        _Row(
          title: a.values.join(' · '),
          detail: [a.kind.label(l10n), l10n.fieldsNotSameMeta].join(' · '),
          trailing: FieldsLink(
            label: l10n.fieldsAskAgain,
            onTap: () => merges.askAgain(a),
          ),
        ),
    ],
  );
}

class _Row extends StatelessWidget {
  const _Row({
    required this.title,
    required this.detail,
    required this.trailing,
  });

  final String title;
  final String detail;
  final Widget trailing;

  @override
  Widget build(BuildContext context) => DecoratedBox(
    decoration: BoxDecoration(
      border: Border(bottom: BorderSide(color: EncoreColors.divider)),
    ),
    child: Padding(
      padding: const EdgeInsets.symmetric(vertical: 8),
      child: Row(
        spacing: 12,
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              spacing: 2,
              children: [
                Text(title, style: EncoreText.sans(size: TextSize.body)),
                Text(
                  detail,
                  style: EncoreText.sans(
                    size: TextSize.footnote,
                    color: EncoreColors.textMuted,
                  ),
                ),
              ],
            ),
          ),
          trailing,
        ],
      ),
    ),
  );
}
