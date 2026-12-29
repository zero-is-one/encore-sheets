import 'package:flutter_tabler_icons/flutter_tabler_icons.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/l10n/l10n.dart';
import '../../../core/models/setlist_folders.dart';
import '../../../core/sample_data/sample_library.dart';
import '../../../core/theme/encore_colors.dart';
import '../../../core/theme/encore_theme.dart';
import '../../../core/widgets/encore_widgets.dart';
import '../browse/browse_models.dart';
import '../browse/filters/filter_header_controls.dart';
import '../browse/filters/setlist_filters.dart';
import '../browse/row_menu_parts.dart';
import '../browse/setlist_browse_list.dart';
import '../open_reader.dart';

/// The setlists shown that [score] is in, in the Setlists popover's order.
List<Setlist> setlistsWith(Score score) {
  final all = Library.shared.visibleSetlists.toList();
  return [
    for (final l in narrowSetlists(
      all,
      tree: setlistTree(all),
      view: SetlistBrowse.shared,
      query: '',
      filters: SetlistFilters.none,
    ))
      if (l.scoreIds.contains(score.id)) l,
  ];
}

/// In the title dropdown's menu: the [setlists] the score is in. Past
/// [most], only the first few, those opened lately ([recent], ids newest
/// first) ahead, then a row for the rest ([onMore]). In two columns when
/// [wide].
class ScoreSetlists extends StatelessWidget {
  const ScoreSetlists({
    required this.score,
    required this.setlists,
    required this.recent,
    required this.wide,
    required this.onOpen,
    required this.onMore,
    super.key,
  });

  static const most = 4;

  final Score score;
  final List<Setlist> setlists;
  final List<String> recent;
  final bool wide;
  final ValueChanged<Setlist> onOpen;
  final VoidCallback onMore;

  List<Setlist> get _shown {
    if (setlists.length <= most) return setlists;
    final byId = {for (final l in setlists) l.id: l};
    return {
      for (final id in recent) ?byId[id],
      ...setlists,
    }.take(most - 1).toList();
  }

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final shown = _shown;
    final rest = setlists.length - shown.length;
    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(10, 8, 10, 4),
          child: Text(
            l10n.scoreMenuInSetlists(setlists.length),
            style: EncoreText.label(color: EncoreColors.textTertiary),
          ),
        ),
        ..._rows(wide, [
          for (final l in shown)
            _SetlistEntry(
              score: score,
              setlist: l,
              wide: wide,
              onTap: () => onOpen(l),
            ),
          if (rest > 0)
            RowMenuItem(
              icon: TablerIcons.dots,
              label: l10n.scoreMenuMoreSetlists(rest),
              more: true,
              onTap: onMore,
            ),
        ]),
      ],
    );
  }
}

/// Every setlist the score is in, scrolling, in the place of the menu's
/// items; the arrow goes back to them.
class ScoreSetlistList extends StatelessWidget {
  const ScoreSetlistList({
    required this.score,
    required this.setlists,
    required this.wide,
    required this.onOpen,
    required this.onBack,
    super.key,
  });

  final Score score;
  final List<Setlist> setlists;
  final bool wide;
  final ValueChanged<Setlist> onOpen;
  final VoidCallback onBack;

  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      Row(
        spacing: 6,
        children: [
          HeaderIconButton(
            icon: TablerIcons.chevron_left,
            tooltip: context.l10n.commonBack,
            onTap: onBack,
          ),
          Expanded(
            child: Text(
              context.l10n.scoreMenuInSetlists(setlists.length),
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: EncoreText.label(color: EncoreColors.textTertiary),
            ),
          ),
        ],
      ),
      const RowMenuDivider(),
      Expanded(
        child: SingleChildScrollView(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: _rows(wide, [
              for (final l in setlists)
                _SetlistEntry(
                  score: score,
                  setlist: l,
                  wide: wide,
                  onTap: () => onOpen(l),
                ),
            ]),
          ),
        ),
      ),
    ],
  );
}

/// [entries] one to a row, or two when [wide].
List<Widget> _rows(bool wide, List<Widget> entries) => !wide
    ? entries
    : [
        for (var i = 0; i < entries.length; i += 2)
          Row(
            spacing: 4,
            children: [
              Expanded(child: entries[i]),
              Expanded(
                child: i + 1 < entries.length
                    ? entries[i + 1]
                    : const SizedBox(),
              ),
            ],
          ),
      ];

/// A setlist the score is in, and the score's place in it: under the name
/// when [wide] (half a row), else after it.
class _SetlistEntry extends StatelessWidget {
  const _SetlistEntry({
    required this.score,
    required this.setlist,
    required this.wide,
    required this.onTap,
  });

  final Score score;
  final Setlist setlist;
  final bool wide;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final at = setlist.placeOf(setlistIndex(setlist, score));
    final place = context.l10n.scoreMenuPosition(at.number, at.of);
    if (!wide) {
      return RowMenuItem(
        icon: TablerIcons.playlist,
        iconColor: EncoreColors.setlist,
        label: setlist.name,
        value: place,
        more: true,
        onTap: onTap,
      );
    }
    return SizedBox(
      height: 44,
      child: Tap(
        onTap: onTap,
        radius: 10,
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 10),
          child: Row(
            spacing: 12,
            children: [
              const AppIcon(
                TablerIcons.playlist,
                size: 15,
                color: EncoreColors.setlist,
              ),
              Expanded(
                child: Column(
                  mainAxisAlignment: MainAxisAlignment.center,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      setlist.name,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: EncoreText.sans(size: TextSize.callout),
                    ),
                    Text(
                      place,
                      maxLines: 1,
                      style: EncoreText.sans(
                        size: TextSize.caption,
                        color: EncoreColors.textMuted,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
