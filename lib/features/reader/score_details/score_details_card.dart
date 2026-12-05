import 'dart:math' as math;

import 'package:flutter_tabler_icons/flutter_tabler_icons.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/l10n/l10n.dart';
import '../../../core/sample_data/sample_library.dart';
import '../../../core/theme/encore_colors.dart';
import '../../../core/theme/encore_theme.dart';
import '../../../core/widgets/encore_widgets.dart';
import '../../../core/widgets/sidebar_parts.dart';
import 'details_midi.dart';
import 'details_properties.dart';
import 'details_properties_menu.dart';
import 'details_sections.dart';

/// Sections in the score details sidebar.
enum DetailsSection {
  properties(TablerIcons.info_circle),
  setlists(TablerIcons.playlist),
  audio(TablerIcons.volume),
  midi(TablerIcons.adjustments_horizontal);

  const DetailsSection(this.icon);
  final IconData icon;

  String label(AppLocalizations l10n) => switch (this) {
    properties => l10n.detailsSectionProperties,
    setlists => l10n.detailsSectionSetlists,
    audio => l10n.detailsSectionAudio,
    // A brand name: the same in every language.
    midi => 'MIDI',
  };
}

/// Score details popup (from the info button in the title dropdowns): a
/// sidebar of sections ("Metadata" + the score's title) and the chosen
/// section's pane, over a dimmed backdrop.
class ScoreDetailsCard extends StatefulWidget {
  const ScoreDetailsCard({
    required this.score,
    required this.onClose,
    this.onNewTab,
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

  /// The properties menu's New tab: the score in a new reader tab. Without
  /// it there is no properties menu.
  final VoidCallback? onNewTab;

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
            child: const ColoredBox(color: Color(0x80000000)),
          ),
        ),
        Center(
          child: SizedBox(
            width: width,
            height: height,
            child: FrostedPanel(
              radius: 24,
              padding: EdgeInsets.zero,
              opacity: 0.97,
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  _sidebar(width < 640 ? 168 : 210),
                  Expanded(child: _pane()),
                ],
              ),
            ),
          ),
        ),
      ],
    );
  }

  Widget _sidebar(double width) => Container(
    width: width,
    padding: const EdgeInsets.fromLTRB(10, 20, 10, 12),
    decoration: BoxDecoration(
      color: EncoreColors.white(0.03),
      border: BorderDirectional(
        end: BorderSide(color: EncoreColors.white(0.08)),
      ),
    ),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 12),
          child: Text(
            context.l10n.detailsTitle,
            style: EncoreText.serif(size: 20),
          ),
        ),
        Padding(
          padding: const EdgeInsets.fromLTRB(12, 2, 12, 16),
          child: Text(
            widget.score.title,
            maxLines: 2,
            overflow: TextOverflow.ellipsis,
            style: EncoreText.sans(size: 12, color: EncoreColors.white(0.5)),
          ),
        ),
        for (final s in DetailsSection.values)
          SidebarNavItem(
            icon: s.icon,
            label: s.label(context.l10n),
            count: '',
            active: _section == s,
            onTap: () => setState(() => _section = s),
          ),
      ],
    ),
  );

  Widget _pane() => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      Padding(
        padding: const EdgeInsetsDirectional.fromSTEB(28, 16, 16, 0),
        child: Row(
          children: [
            Expanded(
              child: Text(
                _section.label(context.l10n),
                style: EncoreText.serif(size: 28, height: 1.1),
              ),
            ),
            if (widget.onNewTab case final open?) ...[
              DetailsPropertiesMenu(onNewTab: open),
              const SizedBox(width: 8),
            ],
            RoundIconButton(
              icon: TablerIcons.x,
              size: 36,
              iconSize: 14,
              background: EncoreColors.white(0.08),
              onTap: widget.onClose,
            ),
          ],
        ),
      ),
      Expanded(
        child: SingleChildScrollView(
          padding: const EdgeInsetsDirectional.fromSTEB(28, 20, 24, 24),
          child: switch (_section) {
            DetailsSection.properties => DetailsProperties(
              key: ValueKey(widget.score.id),
              score: widget.score,
              page: widget.page,
              pageCount: widget.pageCount,
            ),
            DetailsSection.setlists => DetailsSetlists(score: widget.score),
            DetailsSection.audio => DetailsEmpty(
              icon: TablerIcons.volume,
              title: context.l10n.detailsNoRecordings,
              body: context.l10n.detailsNoRecordingsBody,
            ),
            DetailsSection.midi => DetailsMidi(scoreId: widget.score.id),
          },
        ),
      ),
    ],
  );
}
