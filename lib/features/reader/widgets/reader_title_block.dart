import 'package:flutter_tabler_icons/flutter_tabler_icons.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/l10n/l10n.dart';
import '../../../core/sample_data/sample_library.dart';
import '../../../core/theme/encore_colors.dart';
import '../../../core/theme/encore_theme.dart';
import '../../../core/widgets/encore_widgets.dart';
import '../open_reader.dart';
import '../reader_models.dart';

/// Centered title of the reader's top bar. Outside a setlist the composer
/// and page count sit under it; in a setlist an amber eyebrow sits above it
/// ("SPRING RECITAL · 2 OF 5"). Either opens the same title dropdown
/// ([ReaderPop.info]): the score, plus its setlist when reading one.
class ReaderTitleBlock extends StatelessWidget {
  const ReaderTitleBlock({
    required this.score,
    required this.setlist,
    required this.openPop,
    required this.onPop,
    super.key,
  });

  final Score score;
  final Setlist? setlist;
  final ReaderPop? openPop;
  final ValueChanged<ReaderPop> onPop;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final l = setlist;
    if (l == null) {
      return _tap(
        ReaderPop.info,
        Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            _title(),
            Text(
              l10n.toolbarComposerPages(score.composer, score.pages),
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: EncoreText.sans(
                size: 11.5,
                height: 16 / 11.5,
                color: EncoreColors.white(0.5),
              ),
            ),
          ],
        ),
      );
    }
    final index = setlistIndex(l, score);
    final count = l.scoreIds.length;
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        _tap(
          ReaderPop.info,
          Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Flexible(
                child: Text(
                  l10n
                      .toolbarSetlistEyebrow(l.name, index + 1, count)
                      .toUpperCase(),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: EncoreText.label(size: 10, color: EncoreColors.amber),
                ),
              ),
              const SizedBox(width: 5),
              const AppIcon(
                TablerIcons.chevron_down,
                size: 8,
                color: EncoreColors.amber,
              ),
            ],
          ),
          vertical: 1,
        ),
        _tap(ReaderPop.info, _title(), vertical: 1),
      ],
    );
  }

  Widget _title() => Text(
    score.title,
    maxLines: 1,
    overflow: TextOverflow.ellipsis,
    textAlign: TextAlign.center,
    style: EncoreText.serif(size: 18, weight: FontWeight.w500, height: 22 / 18),
  );

  /// [child] as a tap target opening [pop], highlighted while it's open.
  Widget _tap(ReaderPop pop, Widget child, {double vertical = 4}) => Tap(
    onTap: () => onPop(pop),
    radius: 8,
    color: openPop == pop ? EncoreColors.white(0.06) : Colors.transparent,
    child: Padding(
      padding: EdgeInsets.symmetric(horizontal: 10, vertical: vertical),
      child: child,
    ),
  );
}
