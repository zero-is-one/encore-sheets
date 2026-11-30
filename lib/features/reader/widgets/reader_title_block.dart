import 'package:font_awesome_flutter/font_awesome_flutter.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/sample_data/sample_library.dart';
import '../../../core/theme/encore_colors.dart';
import '../../../core/theme/encore_theme.dart';
import '../../../core/widgets/encore_widgets.dart';
import '../open_reader.dart';
import '../reader_models.dart';

/// Centered title of the reader's top bar. Tapping the title always opens
/// score info. In a setlist an amber eyebrow above it ("SPRING RECITAL ·
/// 2 OF 5") opens the setlist, and ‹ › either side open the previous / next
/// piece; otherwise the composer and page count sit under the title.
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
    final l = setlist;
    if (l == null) {
      return _tap(
        ReaderPop.info,
        Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            _title(),
            Text(
              '${score.composer} · ${score.pages} pages',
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
    void go(int i) => replaceReader(context, l.scores[i], setlist: l);
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        _arrow(
          FontAwesomeIcons.chevronLeft,
          index > 0 ? () => go(index - 1) : null,
        ),
        Flexible(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              _tap(
                ReaderPop.setlist,
                Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Flexible(
                      child: Text(
                        '${l.name} · ${index + 1} of $count'.toUpperCase(),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: EncoreText.label(
                          size: 10,
                          color: EncoreColors.amber,
                        ),
                      ),
                    ),
                    const SizedBox(width: 5),
                    const Fa(
                      FontAwesomeIcons.chevronDown,
                      size: 8,
                      color: EncoreColors.amber,
                    ),
                  ],
                ),
                vertical: 1,
              ),
              _tap(ReaderPop.info, _title(), vertical: 1),
            ],
          ),
        ),
        _arrow(
          FontAwesomeIcons.chevronRight,
          index < count - 1 ? () => go(index + 1) : null,
        ),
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

  /// Previous / next piece; dimmed and inert at the setlist's ends.
  Widget _arrow(FaIconData icon, VoidCallback? onTap) => SizedBox.square(
    dimension: 36,
    child: Tap(
      onTap: onTap,
      radius: 18,
      child: Center(
        child: Fa(
          icon,
          size: 13,
          color: onTap == null ? EncoreColors.white(0.2) : EncoreColors.amber,
        ),
      ),
    ),
  );
}
