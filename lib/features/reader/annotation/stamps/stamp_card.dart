import 'dart:math' as math;

import 'package:flutter_tabler_icons/flutter_tabler_icons.dart';
import 'package:material_ui/material_ui.dart';

import '../../../../core/l10n/l10n.dart';
import '../../../../core/theme/encore_colors.dart';
import '../../../../core/theme/encore_theme.dart';
import '../../../../core/widgets/encore_widgets.dart';
import '../annotation_session.dart';
import '../rail/option_controls.dart';
import '../toolbar_parts.dart';
import 'stamp_card_parts.dart';
import 'stamp_maker.dart';
import 'stamp_palette_rows.dart';
import 'stamp_tabs.dart';
import 'stamp_tile.dart';
import 'stamps.dart';

/// Width of the stamps card beside the rail.
const stampCardWidth = 340.0;

/// The Stamps tool's card, beside the rail while Stamps is chosen: search,
/// New stamp and the sliders button, then every stamp in one scrolling
/// list (Favourites, Mine and Recent once they have stamps, then each
/// category) with an index down its side. The sliders button opens the
/// tray: size, opacity and colour new stamps get. Tapping a stamp picks
/// it; tapping the page places it.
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

  /// The stamp picked, which tiles light themselves from.
  late final _chosen = ValueNotifier(widget.session.stamp);

  /// The list of every section, kept while what it shows is unchanged:
  /// the session changes for many things (the pen, the ink selection) and
  /// the prefs for the size slider, none of which the tiles show.
  Widget? _listMemo;
  Object? _listFor;
  var _mineVersion = 0;

  /// How many sections the list has built. Building every stamp at once
  /// held the card back on opening, so it opens with the sections that
  /// fill it and builds the rest one a frame.
  var _built = 0;
  var _growing = false;

  StampPrefs get _prefs => StampPrefs.shared;

  @override
  void initState() {
    super.initState();
    _scroll.addListener(_track);
    widget.session.addListener(_syncChosen);
    CustomStamps.shared.addListener(_mineChanged);
  }

  @override
  void didUpdateWidget(StampCard old) {
    super.didUpdateWidget(old);
    if (old.session != widget.session) {
      old.session.removeListener(_syncChosen);
      widget.session.addListener(_syncChosen);
      _syncChosen();
    }
  }

  @override
  void dispose() {
    widget.session.removeListener(_syncChosen);
    CustomStamps.shared.removeListener(_mineChanged);
    _chosen.dispose();
    _query.dispose();
    _scroll.dispose();
    super.dispose();
  }

  void _syncChosen() => _chosen.value = widget.session.stamp;

  /// The color picker under the tray's swatches; closing it also stops
  /// Pick from page.
  var _pickerOpen = false;

  void _togglePicker() {
    setState(() => _pickerOpen = !_pickerOpen);
    final s = widget.session;
    if (!_pickerOpen && s.onPickColor != null) {
      s.update(() => s.onPickColor = null);
    }
  }

  void _mineChanged() => _mineVersion++;

  GlobalKey _key(String tab) => _sections.putIfAbsent(tab, GlobalKey.new);

  /// Scrolls the list so [tab]'s section is at the top.
  void _jump(String tab) {
    final ctx = _sections[tab]?.currentContext;
    setState(() => _current = tab);
    if (ctx == null) {
      // Not built yet: build every section, then jump.
      if (_built < stampTabsFor(_prefs).length) {
        setState(() => _built = stampTabsFor(_prefs).length);
        WidgetsBinding.instance.addPostFrameCallback((_) {
          if (mounted && _sections[tab]?.currentContext != null) _jump(tab);
        });
      }
      return;
    }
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
        final picker = _prefs.trayOpen && _pickerOpen;
        final tray = _StampTray(
          session: s,
          pickerOpen: picker,
          onPicker: _togglePicker,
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
                    const NewStampButton(),
                    const SizedBox(width: 4),
                    ToolbarButton(
                      icon: TablerIcons.adjustments_horizontal,
                      tooltip: context.l10n.annotationStampSettings,
                      selected: _prefs.trayOpen,
                      onTap: () {
                        if (_pickerOpen) _togglePicker();
                        _prefs.setTrayOpen(!_prefs.trayOpen);
                      },
                    ),
                  ],
                ),
                const SizedBox(height: 8),
                // The color picker is too tall to share the card with the
                // list, so the tray takes the list's place while it's open.
                if (picker)
                  Expanded(child: SingleChildScrollView(child: tray))
                else
                  Expanded(
                    child: _query.text.trim().isNotEmpty
                        ? _results()
                        : Row(
                            crossAxisAlignment: CrossAxisAlignment.stretch,
                            children: [
                              StampIndex(
                                tabs: tabs,
                                // Mine goes when its last stamp is deleted.
                                selected: tabs.contains(_current)
                                    ? _current
                                    : tabs.first,
                                onSelect: _jump,
                              ),
                              const SizedBox(width: 6),
                              Expanded(child: _list(tabs)),
                            ],
                          ),
                  ),
                if (_prefs.trayOpen && !picker) tray,
              ],
            ),
          ),
        );
      },
    );
  }

  Widget _tiles(List<StampDef> stamps) {
    final s = widget.session;
    return Wrap(
      spacing: 4,
      runSpacing: 4,
      children: [
        for (final d in stamps)
          StampTile(
            stamp: d,
            chosen: _chosen,
            // Picked, the card closes for placing it.
            onTap: () => s.update(() {
              s.stamp = d.id;
              s.optionsOpen = false;
            }),
          ),
      ],
    );
  }

  /// Every section, one after another; the same widget again while
  /// nothing it shows has changed, so Flutter skips rebuilding it.
  Widget _list(List<String> tabs) {
    if (_built == 0) _built = _firstSections(tabs);
    if (_built < tabs.length && !_growing) {
      _growing = true;
      WidgetsBinding.instance.addPostFrameCallback((_) {
        _growing = false;
        if (mounted) setState(() => _built++);
      });
    }
    final key = (
      tabs.join('\n'),
      _prefs.favourites.join('\n'),
      _prefs.recent.join('\n'),
      _mineVersion,
      Localizations.localeOf(context),
    );
    final built = _built.clamp(0, tabs.length);
    if (key != _listFor) _sectionMemo.clear();
    if (_listMemo case final memo? when key == _listFor && built == _listOf) {
      return memo;
    }
    _listFor = key;
    _listOf = built;
    return _listMemo = _buildList(tabs.take(built));
  }

  /// Each section's widget, kept while what the list shows is unchanged,
  /// so building one more section doesn't rebuild those above it.
  final _sectionMemo = <String, Widget>{};

  /// How many sections [_listMemo] has.
  var _listOf = 0;

  Widget _section(String t) => _sectionMemo[t] ??= Column(
    key: _key(t),
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      StampSectionLabel(stampTabLabel(context.l10n, t)),
      RepaintBoundary(child: _tiles(stampsShown(t, '', _prefs))),
    ],
  );

  /// How many of [tabs]' sections fill the card when it opens: about as
  /// many stamps as it shows, and always one.
  int _firstSections(List<String> tabs) {
    var n = 0;
    var stamps = 0;
    while (n < tabs.length && (n == 0 || stamps < 60)) {
      stamps += stampsShown(tabs[n++], '', _prefs).length;
    }
    return n;
  }

  Widget _buildList(Iterable<String> tabs) {
    return SingleChildScrollView(
      controller: _scroll,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          for (final t in tabs) _section(t),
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
                  size: TextSize.footnote,
                  color: EncoreColors.textTertiary,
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

/// The card's tray: size, opacity and color new stamps get, and the color
/// picker under them while [pickerOpen].
class _StampTray extends StatelessWidget {
  const _StampTray({
    required this.session,
    required this.pickerOpen,
    required this.onPicker,
  });

  final AnnotationSession session;
  final bool pickerOpen;
  final VoidCallback onPicker;

  @override
  Widget build(BuildContext context) => OptionTray(
    children: [
      const StampSizeRow(),
      const StampOpacityRow(),
      StampColorRow(pickerOpen: pickerOpen, onPicker: onPicker),
      if (pickerOpen) StampColorPicker(session: session, onClose: onPicker),
    ],
  );
}
