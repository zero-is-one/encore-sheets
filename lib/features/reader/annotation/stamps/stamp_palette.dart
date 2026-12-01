import 'package:flutter_tabler_icons/flutter_tabler_icons.dart';
import 'package:material_ui/material_ui.dart';

import '../../../../core/l10n/l10n.dart';
import '../../../../core/theme/encore_colors.dart';
import '../../../../core/theme/encore_theme.dart';
import '../../../../core/widgets/encore_widgets.dart';
import '../annotation_session.dart';
import '../toolbar_parts.dart';
import 'stamp_palette_rows.dart';
import 'stamp_strip.dart';
import 'stamp_tabs.dart';
import 'stamp_tile.dart';
import 'stamps.dart';

/// The Stamps tool's panel: search, a row of tabs (Favourites, Recent,
/// Mine, Dynamics, …), the chosen tab's stamps, and the size and colour
/// new stamps get. Tapping a stamp picks it; tapping the page places it.
/// It folds down to a strip of favourite and recent stamps
/// ([StampStrip]), remembered for next time.
class StampPalette extends StatefulWidget {
  const StampPalette({required this.session, super.key});

  final AnnotationSession session;

  @override
  State<StampPalette> createState() => _StampPaletteState();
}

class _StampPaletteState extends State<StampPalette> {
  final _query = TextEditingController();
  late String _tab;

  StampPrefs get _prefs => StampPrefs.shared;

  @override
  void initState() {
    super.initState();
    _tab =
        stampPaletteTab ??
        (_prefs.favourites.isNotEmpty
            ? favouritesTab
            : _prefs.recent.isNotEmpty
            ? recentTab
            : stampCategories.first.name);
  }

  @override
  void dispose() {
    _query.dispose();
    super.dispose();
  }

  List<String> get _tabs => [
    if (_prefs.favourites.isNotEmpty) favouritesTab,
    if (_prefs.recent.isNotEmpty) recentTab,
    mineTab,
    for (final c in stampCategories) c.name,
  ];

  List<StampDef> get _shown {
    if (_query.text.trim().isNotEmpty) return searchStamps(_query.text);
    return switch (_tab) {
      favouritesTab => [for (final id in _prefs.favourites) ?stampById(id)],
      recentTab => [for (final id in _prefs.recent) ?stampById(id)],
      mineTab => myStamps,
      _ => stampCategories.firstWhere((c) => c.name == _tab).stamps,
    };
  }

  /// Shown when the open tab or search has no stamps.
  String _empty(AppLocalizations l10n) => _query.text.trim().isNotEmpty
      ? l10n.annotationStampNoMatch(_query.text.trim())
      : l10n.annotationStampMineEmpty;

  void _pick(StampDef s) =>
      widget.session.update(() => widget.session.stamp = s.id);

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: Listenable.merge([
        _prefs,
        CustomStamps.shared,
        widget.session,
      ]),
      builder: (context, _) {
        if (_prefs.compact) {
          return StampStrip(
            session: widget.session,
            onExpand: () => _prefs.setCompact(false),
          );
        }
        final tabs = _tabs;
        if (!tabs.contains(_tab)) _tab = tabs.first;
        final shown = _shown;
        final searching = _query.text.trim().isNotEmpty;
        return FrostedPanel(
          width: 460,
          padding: const EdgeInsets.fromLTRB(12, 10, 12, 4),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Row(
                children: [
                  Expanded(
                    child: StampSearchField(
                      controller: _query,
                      onChanged: () => setState(() {}),
                    ),
                  ),
                  const SizedBox(width: 4),
                  ToolbarButton(
                    icon: TablerIcons.chevron_up,
                    tooltip: context.l10n.annotationStampShowLess,
                    onTap: () => _prefs.setCompact(true),
                  ),
                ],
              ),
              const SizedBox(height: 8),
              if (!searching)
                StampTabs(
                  tabs: tabs,
                  selected: _tab,
                  onSelect: (t) => setState(() => _tab = stampPaletteTab = t),
                ),
              const SizedBox(height: 6),
              ConstrainedBox(
                constraints: const BoxConstraints(maxHeight: 208),
                child: shown.isEmpty ? _emptyText() : _grid(shown),
              ),
              const SizedBox(height: 4),
              const StampSizeRow(),
              StampColorRow(penColor: widget.session.pen.color),
            ],
          ),
        );
      },
    );
  }

  Widget _emptyText() => Padding(
    padding: const EdgeInsets.symmetric(vertical: 18),
    child: Text(
      _empty(context.l10n),
      textAlign: TextAlign.center,
      style: EncoreText.sans(size: 12.5, color: EncoreColors.white(0.55)),
    ),
  );

  Widget _grid(List<StampDef> shown) => SingleChildScrollView(
    child: Wrap(
      spacing: 4,
      runSpacing: 4,
      children: [
        for (final s in shown)
          StampTile(
            stamp: s,
            selected: widget.session.stamp == s.id,
            onTap: () => _pick(s),
          ),
      ],
    ),
  );
}
