import 'dart:math' as math;

import 'package:flutter_tabler_icons/flutter_tabler_icons.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/l10n/l10n.dart';
import '../../../core/sample_data/sample_library.dart';
import '../../../core/theme/encore_colors.dart';
import '../../../core/widgets/encore_widgets.dart';
import 'details_header.dart';
import 'details_midi.dart';
import 'details_properties.dart';
import 'details_sections.dart';

/// Sections of the score details, as tabs under its header.
enum DetailsSection {
  properties(TablerIcons.info_circle),
  setlists(TablerIcons.playlist),
  libraries(TablerIcons.books),
  midi(TablerIcons.adjustments_horizontal);

  const DetailsSection(this.icon);
  final IconData icon;

  String label(AppLocalizations l10n) => switch (this) {
    properties => l10n.detailsSectionProperties,
    setlists => l10n.detailsSectionSetlists,
    libraries => l10n.detailsSectionLibraries,
    // A brand name: the same in every language.
    midi => 'MIDI',
  };
}

/// Score details popup (from the info button in the title dropdowns): a
/// header (cover, title, facts), the sections as tabs, and the chosen
/// section's pane across the full width, over a dimmed backdrop.
class ScoreDetailsCard extends StatefulWidget {
  const ScoreDetailsCard({
    required this.score,
    required this.onClose,
    this.onNewTab,
    this.onNewWindow,
    this.onPreview,
    this.onEditSetlist,
    this.page,
    this.pageCount,
    super.key,
  });

  final Score score;

  /// 0-based page open in the reader, and the document's page count; null
  /// when [score] isn't the one open.
  final int? page;
  final int? pageCount;
  final VoidCallback onClose;

  /// New tab, at the end of the tabs row: the score in a new reader tab.
  /// Without it there is no New tab button.
  final VoidCallback? onNewTab;

  /// New window, beside New tab: the score in a window of its own. Without
  /// it (no score windows on this platform) there is no New window button.
  final VoidCallback? onNewWindow;

  /// The eye button over the header's cover: a look through the score's
  /// pages. Without it the cover is just a picture.
  final VoidCallback? onPreview;

  /// Setlists › New setlist with this: the reader closes the card and
  /// opens the new setlist in the setlist editor.
  final ValueChanged<Setlist>? onEditSetlist;

  @override
  State<ScoreDetailsCard> createState() => _ScoreDetailsCardState();
}

class _ScoreDetailsCardState extends State<ScoreDetailsCard> {
  DetailsSection _section = DetailsSection.properties;

  @override
  Widget build(BuildContext context) {
    final size = MediaQuery.sizeOf(context);
    final width = math.min(size.width - 32, 820.0);
    final height = math.min(size.height - 64, 680.0);
    return Stack(
      children: [
        Positioned.fill(
          child: GestureDetector(
            onTap: widget.onClose,
            child: const ColoredBox(color: EncoreColors.shadow),
          ),
        ),
        Center(
          child: SizedBox(
            width: width,
            height: height,
            child: Semantics(
              label: context.l10n.detailsTitle,
              container: true,
              child: FrostedPanel(
                radius: 24,
                padding: EdgeInsets.zero,
                opacity: 0.97,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    DetailsHeader(
                      score: widget.score,
                      page: widget.page,
                      pageCount: widget.pageCount,
                      onClose: widget.onClose,
                      onPreview: widget.onPreview,
                    ),
                    DetailsTabs(
                      score: widget.score,
                      section: _section,
                      onSection: (s) => setState(() => _section = s),
                      onNewTab: widget.onNewTab,
                      onNewWindow: widget.onNewWindow,
                    ),
                    Expanded(child: _pane()),
                  ],
                ),
              ),
            ),
          ),
        ),
      ],
    );
  }

  Widget _pane() => ListenableBuilder(
    listenable: Library.shared,
    builder: (context, _) => SingleChildScrollView(
      padding: const EdgeInsetsDirectional.fromSTEB(28, 22, 28, 24),
      child: _sectionPane(),
    ),
  );

  Widget _sectionPane() => switch (detailsShown(_section)) {
    DetailsSection.properties => DetailsProperties(
      key: ValueKey(widget.score.id),
      score: widget.score,
    ),
    DetailsSection.setlists => DetailsSetlists(
      score: widget.score,
      onCreated: widget.onEditSetlist,
    ),
    DetailsSection.libraries => DetailsLibraries(score: widget.score),
    DetailsSection.midi => DetailsMidi(scoreId: widget.score.id),
  };
}

/// Whether [section]'s tab shows: Libraries only while there is more than
/// one library.
bool detailsHasTab(DetailsSection section) =>
    section != DetailsSection.libraries || !Library.shared.hasOneLibrary;

/// The section shown for [section]: Properties when its tab has gone (the
/// libraries dropped to one while it was open).
DetailsSection detailsShown(DetailsSection section) =>
    detailsHasTab(section) ? section : DetailsSection.properties;
