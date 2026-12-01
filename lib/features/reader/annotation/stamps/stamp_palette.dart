import 'package:flutter_tabler_icons/flutter_tabler_icons.dart';
import 'package:material_ui/material_ui.dart';

import '../../../../core/theme/encore_colors.dart';
import '../../../../core/theme/encore_theme.dart';
import '../../../../core/widgets/encore_widgets.dart';
import '../annotation_session.dart';
import 'stamp_paint.dart';
import 'stamp_tabs.dart';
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
  /// The tab open last, kept while the app runs.
  static String? _lastTab;

  final _query = TextEditingController();
  late String _tab;

  StampPrefs get _prefs => StampPrefs.shared;

  @override
  void initState() {
    super.initState();
    _tab =
        _lastTab ??
        (_prefs.recent.isEmpty ? stampCategories.first.name : recentTab);
  }

  @override
  void dispose() {
    _query.dispose();
    super.dispose();
  }

  List<String> get _tabs => [
    if (_prefs.recent.isNotEmpty) recentTab,
    for (final c in stampCategories) c.name,
  ];

  List<StampDef> get _shown {
    if (_query.text.trim().isNotEmpty) return searchStamps(_query.text);
    if (_tab == recentTab) {
      return [for (final id in _prefs.recent) ?stampById(id)];
    }
    return stampCategories.firstWhere((c) => c.name == _tab).stamps;
  }

  void _pick(StampDef s) {
    widget.session.update(() => widget.session.stamp = s.id);
    _prefs.used(s.id);
  }

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: Listenable.merge([_prefs, widget.session]),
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
                  onSelect: (t) => setState(() => _tab = _lastTab = t),
                ),
              const SizedBox(height: 6),
              ConstrainedBox(
                constraints: const BoxConstraints(maxHeight: 208),
                child: shown.isEmpty
                    ? Padding(
                        padding: const EdgeInsets.symmetric(vertical: 18),
                        child: Text(
                          'No stamps match “${_query.text.trim()}”.',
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
                              _StampTile(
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
              hintText: 'Search stamps',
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
        'Size',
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

class _StampTile extends StatelessWidget {
  const _StampTile({
    required this.stamp,
    required this.selected,
    required this.onTap,
  });

  final StampDef stamp;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final text = stamp is TextStamp;
    return Tooltip(
      message: stampLabel(stamp),
      waitDuration: const Duration(milliseconds: 600),
      child: Tap(
        onTap: onTap,
        radius: 10,
        color: selected
            ? EncoreColors.amber.withValues(alpha: 0.18)
            : EncoreColors.white(0.04),
        child: Container(
          constraints: const BoxConstraints(minWidth: 48),
          height: 46,
          padding: EdgeInsets.symmetric(horizontal: text ? 10 : 0),
          alignment: Alignment.center,
          child: StampPreview(
            stamp: stamp,
            color: selected ? EncoreColors.amber : Colors.white,
          ),
        ),
      ),
    );
  }
}
