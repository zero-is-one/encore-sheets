import 'dart:math' as math;

import 'package:font_awesome_flutter/font_awesome_flutter.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/sample_data/sample_library.dart';
import '../../../core/theme/encore_colors.dart';
import '../../../core/theme/encore_theme.dart';
import '../../../core/widgets/encore_widgets.dart';
import '../../../core/widgets/sidebar_parts.dart';
import 'details_properties.dart';
import 'details_sections.dart';

/// Sections in the score details sidebar.
enum DetailsSection {
  properties('Properties', FontAwesomeIcons.circleInfo),
  setlists('Setlists', FontAwesomeIcons.listOl),
  audio('Audio', FontAwesomeIcons.volumeHigh),
  midi('MIDI', FontAwesomeIcons.sliders),
  libraries('Libraries', FontAwesomeIcons.bookBookmark);

  const DetailsSection(this.label, this.icon);
  final String label;
  final FaIconData icon;
}

/// Score details popup (from the info button in the title dropdowns): a
/// sidebar of sections ("Metadata" + the score's title) and the chosen
/// section's pane, over a dimmed backdrop.
class ScoreDetailsCard extends StatefulWidget {
  const ScoreDetailsCard({
    required this.score,
    required this.page,
    required this.pageCount,
    required this.onClose,
    super.key,
  });

  final Score score;

  /// 0-based page open in the reader, and the document's page count.
  final int page;
  final int pageCount;
  final VoidCallback onClose;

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
      border: Border(right: BorderSide(color: EncoreColors.white(0.08))),
    ),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 12),
          child: Text('Metadata', style: EncoreText.serif(size: 20)),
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
            label: s.label,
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
        padding: const EdgeInsets.fromLTRB(28, 16, 16, 0),
        child: Row(
          children: [
            Expanded(
              child: Text(
                _section.label,
                style: EncoreText.serif(size: 28, height: 1.1),
              ),
            ),
            RoundIconButton(
              icon: FontAwesomeIcons.xmark,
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
          padding: const EdgeInsets.fromLTRB(28, 20, 24, 24),
          child: switch (_section) {
            DetailsSection.properties => DetailsProperties(
              score: widget.score,
              page: widget.page,
              pageCount: widget.pageCount,
            ),
            DetailsSection.setlists => DetailsSetlists(score: widget.score),
            DetailsSection.audio => const DetailsEmpty(
              icon: FontAwesomeIcons.volumeHigh,
              title: 'No recordings linked',
              body:
                  'Link a recording or backing track to play along with '
                  'this score.',
            ),
            DetailsSection.midi => const DetailsEmpty(
              icon: FontAwesomeIcons.sliders,
              title: 'No MIDI commands',
              body:
                  'Send program changes or other MIDI messages when this '
                  'score opens.',
            ),
            DetailsSection.libraries => DetailsLibraries(score: widget.score),
          },
        ),
      ),
    ],
  );
}
