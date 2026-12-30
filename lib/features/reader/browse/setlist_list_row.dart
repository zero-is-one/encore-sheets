import 'package:flutter_tabler_icons/flutter_tabler_icons.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/l10n/l10n.dart';
import '../../../core/sample_data/sample_library.dart';
import '../../../core/theme/encore_colors.dart';
import '../../../core/theme/encore_theme.dart';
import '../../../core/widgets/encore_widgets.dart';
import '../../../core/widgets/here_bar.dart';
import '../../../core/widgets/open_pill.dart';
import 'select_check.dart';

/// Setlist row in the style of [ScoreListRow], on one line: name (+ OPEN
/// pill), then (or under it, [stacked]) its summary, with its [folder] where the list doesn't show
/// folders.
class SetlistListRow extends StatelessWidget {
  const SetlistListRow({
    required this.setlist,
    required this.onTap,
    this.onMenu,
    this.onLongPress,
    this.selected,
    this.folder = '',
    this.icon = false,
    this.stacked = false,
    super.key,
  }) : partly = false,
       place = null,
       _choice = false;

  /// One to tick (Add to setlist): it always leads with a check, and says
  /// nothing of what's open in the reader.
  const SetlistListRow.choice({
    required this.setlist,
    required bool this.selected,
    required this.onTap,
    this.partly = false,
    this.place,
    this.folder = '',
    this.icon = false,
    this.stacked = false,
    super.key,
  }) : onMenu = null,
       onLongPress = null,
       _choice = true;

  final Setlist setlist;
  final VoidCallback onTap;

  final bool _choice;

  /// A choice only some of the scores are in.
  final bool partly;

  /// The score's place in a ticked choice ("7 of 12"), at the end of the row.
  final String? place;

  /// The path of the folder it's in, to say beside it.
  final String folder;

  /// Leads with a setlist icon, to line up with the folders around it.
  final bool icon;

  /// The summary goes under the name, so both have the row's width.
  final bool stacked;

  /// Long-pressing the row, anchored to the row.
  final ValueChanged<Rect>? onLongPress;

  /// In select mode, whether the row is selected: the row leads with a
  /// checkbox and drops its ⋯ button. Null outside select mode.
  final bool? selected;

  /// Opens the row's ⋯ menu (edit, share), anchored to its button.
  /// Without it the row ends in a chevron.
  final ValueChanged<Rect>? onMenu;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final selected = this.selected;
    final open = setlist.placeOf(setlist.position - 1);
    final row = Tap(
      onTap: onTap,
      onLongPress: switch (onLongPress) {
        final long? => () => long(rectOf(context)),
        null => null,
      },
      radius: 10,
      color: selected ?? false
          ? EncoreColors.amber.withValues(alpha: 0.14)
          : _here
          ? EncoreColors.hereFill
          : Colors.transparent,
      child: HereBar(
        here: _here,
        child: Padding(
          padding: EdgeInsetsDirectional.fromSTEB(icon ? 26 : 12, 10, 16, 10),
          child: Row(
            children: [
              if (selected != null) ...[
                SelectCheck(selected: selected, partly: partly),
                const SizedBox(width: 12),
              ] else if (icon) ...[
                const AppIcon(
                  TablerIcons.playlist,
                  size: 16,
                  color: EncoreColors.setlist,
                ),
                const SizedBox(width: 10),
              ],
              Expanded(child: stacked ? _stackedText(l10n) : _text(l10n)),
              if (_here || place != null) ...[
                const SizedBox(width: 12),
                Text(
                  place ?? l10n.setlistOpenPosition(open.number, open.of),
                  style: EncoreText.sans(
                    size: TextSize.caption,
                    weight: FontWeight.w600,
                    color: EncoreColors.setlist,
                  ),
                ),
              ],
              const SizedBox(width: 8),
              if (_choice)
                const SizedBox(height: 36)
              else if (selected != null)
                const SizedBox.square(dimension: 36)
              else if (onMenu case final menu?)
                Builder(
                  builder: (context) => RoundIconButton(
                    tooltip: context.l10n.commonMore,
                    size: 36,
                    iconSize: 15,
                    icon: TablerIcons.dots,
                    background: Colors.transparent,
                    foreground: EncoreColors.textMuted,
                    onTap: () => menu(rectOf(context)),
                  ),
                )
              else
                AppIcon(
                  TablerIcons.chevron_right,
                  size: 11,
                  color: EncoreColors.iconFaint,
                  directional: true,
                ),
            ],
          ),
        ),
      ),
    );
    if (!_choice) return row;
    return Semantics(checked: selected, mixed: partly, child: row);
  }

  /// The one open in the reader, where that's said.
  bool get _here => setlist.active && !_choice;

  Widget _name() => Text(
    setlist.name,
    maxLines: 1,
    overflow: TextOverflow.ellipsis,
    style: EncoreText.sans(
      size: TextSize.body,
      weight: FontWeight.w600,
      color: Colors.white,
    ),
  );

  Widget _openPill() => const Padding(
    padding: EdgeInsetsDirectional.only(start: 8),
    child: OpenPill(compact: true),
  );

  TextStyle get _muted =>
      EncoreText.sans(size: TextSize.footnote, color: EncoreColors.textMuted);

  /// Name, then the summary, on one line.
  Widget _text(AppLocalizations l10n) => Row(
    children: [
      Flexible(flex: 3, child: _name()),
      if (_here) _openPill(),
      const SizedBox(width: 10),
      Flexible(flex: folder.isEmpty ? 2 : 3, child: _summary(l10n)),
    ],
  );

  Widget _stackedText(AppLocalizations l10n) => Column(
    crossAxisAlignment: CrossAxisAlignment.start,
    spacing: 2,
    children: [
      Row(
        children: [
          Flexible(child: _name()),
          if (_here) _openPill(),
        ],
      ),
      _summary(l10n),
    ],
  );

  Widget _summary(AppLocalizations l10n) => Text(
    [
      l10n.setlistRowScoreCount(setlist.count),
      if (folder.isNotEmpty) folder,
    ].join(' · '),
    maxLines: 1,
    overflow: TextOverflow.ellipsis,
    style: _muted,
  );
}
