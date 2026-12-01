import 'package:flutter_tabler_icons/flutter_tabler_icons.dart';
import 'package:material_ui/material_ui.dart';

import '../../../../core/l10n/l10n.dart';
import '../../../../core/theme/encore_colors.dart';
import '../../../../core/theme/encore_theme.dart';
import '../../../../core/widgets/encore_widgets.dart';
import '../annotation_session.dart';
import 'stamp_tabs.dart';
import 'stamp_tile.dart';
import 'stamps.dart';

/// The Stamps tool's panel: search, a row of tabs (Recent, Dynamics,
/// Accidentals, …), the chosen tab's stamps, and the size new stamps get.
/// Tapping a stamp picks it; tapping the page places it.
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
        (_prefs.recent.isEmpty ? stampCategories.first.name : recentTab);
  }

  @override
  void dispose() {
    _query.dispose();
    super.dispose();
  }

  List<String> get _tabs => [
    if (_prefs.recent.isNotEmpty) recentTab,
    mineTab,
    for (final c in stampCategories) c.name,
  ];

  List<StampDef> get _shown {
    if (_query.text.trim().isNotEmpty) return searchStamps(_query.text);
    if (_tab == recentTab) {
      return [for (final id in _prefs.recent) ?stampById(id)];
    }
    if (_tab == mineTab) return myStamps;
    return stampCategories.firstWhere((c) => c.name == _tab).stamps;
  }

  /// Shown when the open tab or search has no stamps.
  String _empty(AppLocalizations l10n) => _query.text.trim().isNotEmpty
      ? l10n.annotationStampNoMatch(_query.text.trim())
      : l10n.annotationStampMineEmpty;

  void _pick(StampDef s) {
    widget.session.update(() => widget.session.stamp = s.id);
    _prefs.used(s.id);
  }

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: Listenable.merge([
        _prefs,
        CustomStamps.shared,
        widget.session,
      ]),
      builder: (context, _) {
        final tabs = _tabs;
        if (!tabs.contains(_tab)) _tab = tabs.first;
        final shown = _shown;
        final searching = _query.text.trim().isNotEmpty;
        return FrostedPanel(
          width: 460,
          padding: const EdgeInsets.fromLTRB(12, 10, 12, 8),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              _searchField(),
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
                child: shown.isEmpty
                    ? Padding(
                        padding: const EdgeInsets.symmetric(vertical: 18),
                        child: Text(
                          _empty(context.l10n),
                          textAlign: TextAlign.center,
                          style: EncoreText.sans(
                            size: 12.5,
                            color: EncoreColors.white(0.55),
                          ),
                        ),
                      )
                    : SingleChildScrollView(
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
                      ),
              ),
              const SizedBox(height: 4),
              _sizeRow(),
            ],
          ),
        );
      },
    );
  }

  Widget _searchField() => Container(
    height: 36,
    padding: const EdgeInsets.symmetric(horizontal: 10),
    decoration: BoxDecoration(
      color: EncoreColors.white(0.07),
      borderRadius: BorderRadius.circular(10),
    ),
    child: Row(
      children: [
        AppIcon(TablerIcons.search, size: 14, color: EncoreColors.white(0.5)),
        const SizedBox(width: 8),
        Expanded(
          child: TextField(
            controller: _query,
            onChanged: (_) => setState(() {}),
            style: EncoreText.sans(size: 14),
            decoration: InputDecoration(
              isDense: true,
              border: InputBorder.none,
              hintText: context.l10n.annotationStampSearchHint,
              hintStyle: EncoreText.sans(
                size: 14,
                color: EncoreColors.white(0.35),
              ),
            ),
          ),
        ),
        if (_query.text.isNotEmpty)
          GestureDetector(
            onTap: () => setState(_query.clear),
            child: AppIcon(
              TablerIcons.x,
              size: 14,
              color: EncoreColors.white(0.6),
            ),
          ),
      ],
    ),
  );

  Widget _sizeRow() => Row(
    children: [
      Text(
        context.l10n.annotationStampSize,
        style: EncoreText.sans(size: 12, color: EncoreColors.white(0.55)),
      ),
      Expanded(
        child: SliderTheme(
          data: SliderThemeData(
            activeTrackColor: EncoreColors.amber,
            thumbColor: EncoreColors.amber,
            inactiveTrackColor: EncoreColors.white(0.15),
            overlayShape: SliderComponentShape.noOverlay,
          ),
          child: Slider(
            value: _prefs.size,
            min: StampPrefs.minSize,
            max: StampPrefs.maxSize,
            onChanged: _prefs.setSize,
          ),
        ),
      ),
      SizedBox(
        width: 34,
        child: Text(
          '${_prefs.size.round()}',
          textAlign: TextAlign.end,
          style: EncoreText.sans(size: 12, color: EncoreColors.white(0.55)),
        ),
      ),
    ],
  );
}
