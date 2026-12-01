import 'package:flutter_tabler_icons/flutter_tabler_icons.dart';
import 'package:material_ui/material_ui.dart';

import '../../../../core/l10n/l10n.dart';
import '../../../../core/theme/encore_colors.dart';
import '../../../../core/theme/encore_theme.dart';
import '../annotation_session.dart';
import 'stamp_dock_parts.dart';
import 'stamp_draft.dart';
import 'stamp_maker.dart';
import 'stamp_palette_rows.dart';
import 'stamp_tabs.dart';
import 'stamp_tile.dart';
import 'stamps.dart';

/// Width of the stamps panel docked beside the page.
const stampDockWidth = 320.0;

/// The Stamps tool's panel: the chosen stamp large, the tabs (a rail of
/// icons down the side when [side], a row of chips otherwise), search,
/// the tab's stamps, and the size, opacity and colour new stamps get.
/// Tapping a stamp picks it; tapping the page places it. New stamp turns
/// the panel into the stamp maker.
class StampDock extends StatefulWidget {
  const StampDock({required this.session, this.side = true, super.key});

  final AnnotationSession session;
  final bool side;

  @override
  State<StampDock> createState() => _StampDockState();
}

class _StampDockState extends State<StampDock> {
  final _query = TextEditingController();
  late String _tab = firstStampTab(_prefs);

  StampPrefs get _prefs => StampPrefs.shared;

  @override
  void dispose() {
    _query.dispose();
    super.dispose();
  }

  void _select(String t) => setState(() {
    _tab = stampPaletteTab = t;
    _query.clear();
  });

  @override
  Widget build(BuildContext context) {
    final s = widget.session;
    return ListenableBuilder(
      listenable: Listenable.merge([
        _prefs,
        CustomStamps.shared,
        s,
        stampMaker,
      ]),
      builder: (context, _) {
        // Saving a stamp opens Mine.
        if (stampPaletteTab case final t? when t != _tab) _tab = t;
        final tabs = stampTabsFor(_prefs);
        if (!tabs.contains(_tab)) _tab = tabs.first;
        final draft = stampMaker.value;
        return Padding(
          padding: const EdgeInsets.fromLTRB(12, 12, 12, 8),
          child: draft != null
              ? SingleChildScrollView(
                  child: StampMaker(draft: draft, session: s),
                )
              : Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    StampHeader(
                      stamp: s.stamp,
                      color: _prefs.color ?? s.pen.color,
                      large: widget.side,
                      foldIcon: widget.side
                          ? TablerIcons.chevron_right
                          : TablerIcons.chevron_down,
                    ),
                    const SizedBox(height: 8),
                    Expanded(child: _body(tabs)),
                    const SizedBox(height: 6),
                    const StampSizeRow(),
                    const StampOpacityRow(),
                    StampColorRow(penColor: s.pen.color),
                  ],
                ),
        );
      },
    );
  }

  Widget _body(List<String> tabs) {
    final searching = _query.text.trim().isNotEmpty;
    final grid = Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        StampSearchField(controller: _query, onChanged: () => setState(() {})),
        const SizedBox(height: 8),
        if (!widget.side && !searching) ...[
          StampTabs(
            tabs: tabs,
            selected: _tab,
            onSelect: _select,
            scroll: true,
          ),
          const SizedBox(height: 8),
        ],
        Expanded(child: _grid(searching)),
      ],
    );
    if (!widget.side) return grid;
    return Row(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        StampRail(
          tabs: tabs,
          selected: searching ? null : _tab,
          onSelect: _select,
        ),
        const SizedBox(width: 8),
        Expanded(child: grid),
      ],
    );
  }

  Widget _grid(bool searching) {
    final s = widget.session;
    final shown = stampsShown(_tab, _query.text, _prefs);
    final l10n = context.l10n;
    final mine = !searching && _tab == mineTab;
    return SingleChildScrollView(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          if (widget.side && !searching)
            Padding(
              padding: const EdgeInsets.only(bottom: 6),
              child: Text(
                stampTabLabel(l10n, _tab),
                style: EncoreText.sans(
                  size: 12,
                  weight: FontWeight.w600,
                  color: EncoreColors.white(0.55),
                ),
              ),
            ),
          if (shown.isEmpty && (searching || mine))
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 8),
              child: Text(
                searching
                    ? l10n.annotationStampNoMatch(_query.text.trim())
                    : l10n.annotationStampMineEmpty,
                style: EncoreText.sans(
                  size: 12.5,
                  color: EncoreColors.white(0.55),
                ),
              ),
            ),
          Wrap(
            spacing: 4,
            runSpacing: 4,
            children: [
              for (final d in shown)
                StampTile(
                  stamp: d,
                  selected: s.stamp == d.id,
                  onTap: () => s.update(() => s.stamp = d.id),
                ),
              if (mine) const NewStampTile(),
            ],
          ),
          if (searching)
            MakeFromSearch(
              query: _query.text,
              onTap: () {
                final text = _query.text.trim();
                _query.clear();
                openStampMaker(text: text);
              },
            ),
        ],
      ),
    );
  }
}
