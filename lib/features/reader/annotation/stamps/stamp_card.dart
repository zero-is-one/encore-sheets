import 'dart:math' as math;

import 'package:flutter_tabler_icons/flutter_tabler_icons.dart';
import 'package:material_ui/material_ui.dart';

import '../../../../core/l10n/l10n.dart';
import '../../../../core/theme/encore_colors.dart';
import '../../../../core/theme/encore_theme.dart';
import '../../../../core/widgets/encore_widgets.dart';
import '../annotation_session.dart';
import '../toolbar_parts.dart';
import 'stamp_card_parts.dart';
import 'stamp_maker.dart';
import 'stamp_palette_rows.dart';
import 'stamp_tabs.dart';
import 'stamp_tile.dart';
import 'stamps.dart';

/// Width of the stamps card beside the rail.
const stampCardWidth = 340.0;

/// The Stamps tool's card, beside the rail while Stamps is chosen: search
/// and the sliders button, then every stamp in one scrolling list (Recent
/// first, then Mine and each category) with an index down its side. The
/// sliders button opens the tray: size, opacity and colour new stamps get,
/// and New stamp. Tapping a stamp picks it; tapping the page places it.
class StampCard extends StatefulWidget {
  const StampCard({required this.session, super.key});

  final AnnotationSession session;

  @override
  State<StampCard> createState() => _StampCardState();
}

class _StampCardState extends State<StampCard> {
  final _query = TextEditingController();
  final _scroll = ScrollController();
  final _sections = <String, GlobalKey>{};

  /// The section at the top of the list, lit in the index.
  String? _current;

  StampPrefs get _prefs => StampPrefs.shared;

  @override
  void initState() {
    super.initState();
    _scroll.addListener(_track);
  }

  @override
  void dispose() {
    _query.dispose();
    _scroll.dispose();
    super.dispose();
  }

  GlobalKey _key(String tab) => _sections.putIfAbsent(tab, GlobalKey.new);

  /// Scrolls the list so [tab]'s section is at the top.
  void _jump(String tab) {
    final ctx = _sections[tab]?.currentContext;
    setState(() => _current = tab);
    if (ctx == null) return;
    Scrollable.ensureVisible(
      ctx,
      duration: MediaQuery.disableAnimationsOf(context)
          ? Duration.zero
          : const Duration(milliseconds: 220),
      curve: Curves.easeOutCubic,
    );
  }

  /// Lights the index button of the section now at the top of the list.
  void _track() {
    final list = _scroll.position.context.storageContext.findRenderObject();
    if (list is! RenderBox) return;
    String? top;
    for (final MapEntry(:key, :value) in _sections.entries) {
      final box = value.currentContext?.findRenderObject();
      if (box is! RenderBox || !box.attached) continue;
      final y = box.localToGlobal(Offset.zero, ancestor: list).dy;
      if (y <= 12) top = key;
    }
    if (top != null && top != _current) setState(() => _current = top);
  }

  @override
  Widget build(BuildContext context) {
    final s = widget.session;
    return ListenableBuilder(
      listenable: Listenable.merge([_prefs, CustomStamps.shared, s]),
      builder: (context, _) {
        final tabs = stampTabsFor(_prefs);
        // After saving a stamp the list opens on Mine.
        if (stampPaletteTab case final t?) {
          stampPaletteTab = null;
          WidgetsBinding.instance.addPostFrameCallback((_) {
            if (mounted) _jump(t);
          });
        }
        final screen = MediaQuery.sizeOf(context).height;
        final height = math.max(
          260.0,
          math.min(_prefs.trayOpen ? 580.0 : 460.0, screen - 120),
        );
        return FrostedPanel(
          radius: 22,
          width: stampCardWidth,
          padding: const EdgeInsets.all(12),
          child: SizedBox(
            height: height,
            child: Column(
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
                    const SizedBox(width: 6),
                    ToolbarButton(
                      icon: TablerIcons.adjustments_horizontal,
                      tooltip: context.l10n.annotationStampSettings,
                      selected: _prefs.trayOpen,
                      onTap: () => _prefs.setTrayOpen(!_prefs.trayOpen),
                    ),
                  ],
                ),
                const SizedBox(height: 8),
                Expanded(
                  child: _query.text.trim().isNotEmpty
                      ? _results()
                      : Row(
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          children: [
                            StampIndex(
                              tabs: tabs,
                              selected: _current ?? tabs.first,
                              onSelect: _jump,
                            ),
                            const SizedBox(width: 6),
                            Expanded(child: _list(tabs)),
                          ],
                        ),
                ),
                if (_prefs.trayOpen) _StampTray(penColor: s.pen.color),
              ],
            ),
          ),
        );
      },
    );
  }

  Widget _tiles(List<StampDef> stamps, {bool newTile = false}) {
    final s = widget.session;
    return Wrap(
      spacing: 4,
      runSpacing: 4,
      children: [
        for (final d in stamps)
          StampTile(
            stamp: d,
            selected: s.stamp == d.id,
            onTap: () => s.update(() => s.stamp = d.id),
          ),
        if (newTile) const NewStampTile(),
      ],
    );
  }

  /// Every section, one after another.
  Widget _list(List<String> tabs) {
    final l10n = context.l10n;
    return SingleChildScrollView(
      controller: _scroll,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          for (final t in tabs)
            Column(
              key: _key(t),
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                StampSectionLabel(stampTabLabel(l10n, t)),
                if (t == mineTab && myStamps.isEmpty)
                  Padding(
                    padding: const EdgeInsets.only(bottom: 6),
                    child: Text(
                      l10n.annotationStampMineEmpty,
                      style: EncoreText.sans(
                        size: 12.5,
                        color: EncoreColors.white(0.55),
                      ),
                    ),
                  ),
                _tiles(stampsShown(t, '', _prefs), newTile: t == mineTab),
              ],
            ),
          // Room for the last section to scroll to the top.
          const SizedBox(height: 160),
        ],
      ),
    );
  }

  /// What a search found, and an offer to make a text stamp of it.
  Widget _results() {
    final l10n = context.l10n;
    final shown = stampsShown('', _query.text, _prefs);
    return SingleChildScrollView(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          if (shown.isEmpty)
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 8),
              child: Text(
                l10n.annotationStampNoMatch(_query.text.trim()),
                style: EncoreText.sans(
                  size: 12.5,
                  color: EncoreColors.white(0.55),
                ),
              ),
            ),
          _tiles(shown),
          MakeFromSearch(
            query: _query.text,
            onTap: () {
              final text = _query.text.trim();
              _query.clear();
              setState(() {});
              openStampMaker(text: text);
            },
          ),
        ],
      ),
    );
  }
}

/// The card's tray: size, opacity and colour new stamps get, and New
/// stamp.
class _StampTray extends StatelessWidget {
  const _StampTray({required this.penColor});

  final Color penColor;

  @override
  Widget build(BuildContext context) => Container(
    margin: const EdgeInsets.only(top: 10),
    padding: const EdgeInsets.fromLTRB(12, 8, 12, 10),
    decoration: BoxDecoration(
      color: EncoreColors.white(0.04),
      borderRadius: BorderRadius.circular(14),
      border: Border.all(color: EncoreColors.white(0.06)),
    ),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      mainAxisSize: MainAxisSize.min,
      children: [
        const StampSizeRow(),
        const StampOpacityRow(),
        StampColorRow(penColor: penColor),
        const SizedBox(height: 8),
        Align(
          alignment: AlignmentDirectional.centerEnd,
          child: ToolbarPill(
            label: context.l10n.annotationStampNew,
            icon: TablerIcons.plus,
            onTap: openStampMaker,
          ),
        ),
      ],
    ),
  );
}
